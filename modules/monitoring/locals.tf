# =============================================================================
# File   : modules/monitoring/locals.tf
# Purpose: Local values (names, tags and other computed values) used in this folder.
# =============================================================================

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
