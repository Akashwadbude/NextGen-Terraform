# =============================================================================
# File   : modules/monitoring/main.tf
# Purpose: Monitoring module: kube-prometheus-stack in namespace "monitoring".
#            - Prometheus     -> scrapes nodes, pods, kube-state-metrics; 15 days of metrics
#            - Alertmanager   -> groups alerts; sends pod failures to the incident assistant (SNS)
#            - Grafana        -> dashboards (Kubernetes ones ship with the chart) and alerting
#            - gp3 StorageClass for the Prometheus, Alertmanager and Grafana volumes
#
# FLOW OF ONE ALERT:
#   Prometheus rule fires (e.g. KubePodCrashLooping in qa-uae)
#   -> Alertmanager route "incident-assistant" (only app namespaces, only the alerts
#      in var.incident_alertnames; Watchdog and info alerts are dropped)
#   -> sns_configs: publish JSON to var.incident_topic_arn, signed with SigV4 using the
#      IRSA role below (no keys)
#   -> modules/incident-assistant Lambda reads pod logs and events, asks Bedrock, emails the team
# =============================================================================

data "aws_region" "current" {}

locals {
  namespace       = "monitoring"
  alertmanager_sa = "alertmanager"
  use_incident    = var.incident_topic_arn != null

  # Regex of the app namespaces, e.g. "dev|qa-uae|qa-ksa".
  namespace_regex = join("|", var.app_namespaces)
  alert_regex     = join("|", var.incident_alertnames)

  # Body of each SNS message. Alertmanager renders this Go template; the Lambda parses it
  # as JSON. Only plain labels go in raw; the description has quotes, backslashes and
  # newlines replaced so the JSON stays valid.
  sns_message = <<-TPL
    {"cluster":"${var.cluster_name}","status":"{{ .Status }}","alerts":[{{ range $i, $a := .Alerts }}{{ if $i }},{{ end }}{"alertname":"{{ $a.Labels.alertname }}","namespace":"{{ $a.Labels.namespace }}","pod":"{{ $a.Labels.pod }}","container":"{{ $a.Labels.container }}","deployment":"{{ $a.Labels.deployment }}","job_name":"{{ $a.Labels.job_name }}","severity":"{{ $a.Labels.severity }}","startsAt":"{{ $a.StartsAt }}","description":"{{ reReplaceAll "[\"\\\\\n]" " " $a.Annotations.description }}"}{{ end }}]}
  TPL

  incident_route = local.use_incident ? [{
    receiver = "incident-assistant"
    matchers = [
      "alertname =~ \"${local.alert_regex}\"",
      "namespace =~ \"${local.namespace_regex}\"",
    ]
    # One email per pod per 4 hours while it stays broken: limits Bedrock calls and noise.
    group_by        = ["alertname", "namespace", "pod"]
    repeat_interval = "4h"
  }] : []

  incident_receiver = local.use_incident ? [{
    name = "incident-assistant"
    sns_configs = [{
      topic_arn     = var.incident_topic_arn
      sigv4         = { region = data.aws_region.current.region }
      subject       = "[{{ .CommonLabels.alertname }}] {{ .CommonLabels.namespace }}"
      message       = trimspace(local.sns_message)
      send_resolved = false
    }]
  }] : []
}

# -----------------------------------------------------------------------------
# IRSA role for Alertmanager: may publish to the incident topic only.
# The topic is encrypted with the AWS managed key alias/aws/sns, so publishing also
# needs GenerateDataKey/Decrypt, allowed only when called through SNS.
# -----------------------------------------------------------------------------
data "aws_iam_policy_document" "alertmanager" {
  count = local.use_incident ? 1 : 0

  statement {
    actions   = ["sns:Publish"]
    resources = [var.incident_topic_arn]
  }

  statement {
    actions   = ["kms:GenerateDataKey*", "kms:Decrypt"]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["sns.${data.aws_region.current.region}.amazonaws.com"]
    }
  }
}

module "irsa_alertmanager" {
  source = "../irsa-role"
  count  = local.use_incident ? 1 : 0

  name              = "${var.name}-irsa-alertmanager"
  oidc_provider_arn = var.oidc_provider_arn
  oidc_issuer_url   = var.oidc_issuer_url
  service_accounts  = ["${local.namespace}:${local.alertmanager_sa}"]
  policy_json       = data.aws_iam_policy_document.alertmanager[0].json
  tags              = var.tags
}

# -----------------------------------------------------------------------------
# kube-prometheus-stack
# -----------------------------------------------------------------------------
resource "helm_release" "kube_prometheus_stack" {
  name             = "kube-prometheus-stack"
  namespace        = local.namespace
  create_namespace = true
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = var.chart_version
  timeout          = 900

  values = [yamlencode({
    # Encrypted gp3 volumes (EBS CSI driver add-on from 02-eks). EKS no longer marks a
    # default StorageClass, so every volume below names this one.
    extraManifests = [{
      apiVersion           = "storage.k8s.io/v1"
      kind                 = "StorageClass"
      metadata             = { name = "gp3" }
      provisioner          = "ebs.csi.aws.com"
      volumeBindingMode    = "WaitForFirstConsumer"
      allowVolumeExpansion = true
      reclaimPolicy        = "Delete"
      parameters           = { type = "gp3", encrypted = "true" }
    }]

    prometheus = {
      prometheusSpec = {
        retention = var.prometheus_retention
        # Every cluster label in Grafana and alerts says which cluster it came from.
        externalLabels = { cluster = var.cluster_name }
        # Pick up ServiceMonitors / PodMonitors / rules from every namespace, not only
        # ones labelled for this Helm release, so each app chart can ship its own.
        serviceMonitorSelectorNilUsesHelmValues = false
        podMonitorSelectorNilUsesHelmValues     = false
        ruleSelectorNilUsesHelmValues           = false
        resources = {
          requests = { cpu = "500m", memory = "2Gi" }
          limits   = { memory = "4Gi" }
        }
        storageSpec = {
          volumeClaimTemplate = {
            spec = {
              storageClassName = "gp3"
              accessModes      = ["ReadWriteOnce"]
              resources        = { requests = { storage = "${var.prometheus_storage_gb}Gi" } }
            }
          }
        }
      }
    }

    alertmanager = {
      serviceAccount = {
        name = local.alertmanager_sa
        annotations = local.use_incident ? {
          "eks.amazonaws.com/role-arn" = module.irsa_alertmanager[0].arn
        } : {}
      }
      alertmanagerSpec = {
        storage = {
          volumeClaimTemplate = {
            spec = {
              storageClassName = "gp3"
              accessModes      = ["ReadWriteOnce"]
              resources        = { requests = { storage = "5Gi" } }
            }
          }
        }
      }
      config = {
        global = { resolve_timeout = "5m" }
        route = {
          receiver        = "null"
          group_by        = ["alertname", "namespace"]
          group_wait      = "30s"
          group_interval  = "5m"
          repeat_interval = "12h"
          routes = concat(
            [{ receiver = "null", matchers = ["alertname =~ \"Watchdog|InfoInhibitor\""] }],
            local.incident_route,
          )
        }
        receivers = concat([{ name = "null" }], local.incident_receiver)
        # A critical alert silences the matching warning for the same pod.
        inhibit_rules = [{
          source_matchers = ["severity = critical"]
          target_matchers = ["severity =~ warning|info"]
          equal           = ["namespace", "alertname"]
        }]
      }
    }

    grafana = {
      # admin.existingSecret left empty: the chart creates a random admin password in
      # Secret monitoring/kube-prometheus-stack-grafana (key admin-password).
      persistence = {
        enabled          = true
        type             = "pvc"
        storageClassName = "gp3"
        size             = "10Gi"
      }
      defaultDashboardsTimezone = "browser"
      # Ingress only when grafana_hostname is set (otherwise: kubectl port-forward).
      ingress = {
        enabled          = var.grafana_hostname != null
        ingressClassName = "alb"
        hosts            = compact([var.grafana_hostname])
        annotations = {
          # Internal ALB: Grafana is reachable from the VPN / office network only.
          "alb.ingress.kubernetes.io/scheme"          = "internal"
          "alb.ingress.kubernetes.io/target-type"     = "ip"
          "alb.ingress.kubernetes.io/listen-ports"    = "[{\"HTTPS\":443}]"
          "alb.ingress.kubernetes.io/certificate-arn" = coalesce(var.certificate_arn, "none")
        }
      }
    }
  })]
}
