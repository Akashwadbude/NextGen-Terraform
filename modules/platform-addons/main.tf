# =============================================================================
# File   : modules/platform-addons/main.tf
# Purpose: Platform add-ons module: cluster services installed with Helm.
#            - AWS Load Balancer Controller  -> creates ALBs from Kubernetes Ingresses
#            - Cluster Autoscaler           -> adds/removes nodes as load changes
#            - External Secrets Operator    -> copies Secrets Manager secrets into Kubernetes
#            - metrics-server               -> CPU/memory metrics for pod autoscaling (HPA)
#          Each service that calls AWS gets its own least-privilege IRSA role.
# =============================================================================

# Region, account and partition, used in Helm values and IAM ARNs below.
data "aws_region" "current" {}
data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

locals {
  region     = data.aws_region.current.region
  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition
}

# ================================================================ AWS Load Balancer Controller
# IAM role for the AWS Load Balancer Controller, using the official policy file from
# kubernetes-sigs/aws-load-balancer-controller (docs/install/iam_policy.json).
module "irsa_lb_controller" {
  source = "../irsa-role"

  name              = "${var.name}-irsa-aws-lb-controller"
  oidc_provider_arn = var.oidc_provider_arn
  oidc_issuer_url   = var.oidc_issuer_url
  service_accounts  = ["kube-system:aws-load-balancer-controller"]
  # Official policy from kubernetes-sigs/aws-load-balancer-controller docs/install/iam_policy.json
  policy_json = file("${path.module}/policies/aws-load-balancer-controller.json")
  tags        = var.tags
}

# AWS Load Balancer Controller: turns each Kubernetes Ingress into an ALB (and Service
# type LoadBalancer into an NLB). Replaces the load balancer used in front of the servers.
resource "helm_release" "aws_load_balancer_controller" {
  name       = "aws-load-balancer-controller"
  namespace  = "kube-system"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = var.chart_versions.aws_load_balancer_controller
  wait       = true
  timeout    = 600

  values = [yamlencode({
    clusterName  = var.cluster_name
    region       = local.region
    vpcId        = var.vpc_id
    replicaCount = 2 # two controller pods for availability
    serviceAccount = {
      create = true
      name   = "aws-load-balancer-controller"
      annotations = {
        "eks.amazonaws.com/role-arn" = module.irsa_lb_controller.arn
      }
    }
    defaultTags = {
      Company   = "NextGen"
      ManagedBy = "aws-load-balancer-controller"
      Cluster   = var.cluster_name
    }
  })]
}

# ================================================================ Cluster Autoscaler
# Cluster Autoscaler permissions: read all Auto Scaling groups, but change capacity
# only on groups tagged as owned by this cluster.
data "aws_iam_policy_document" "cluster_autoscaler" {
  statement {
    sid = "Describe"
    actions = [
      "autoscaling:DescribeAutoScalingGroups",
      "autoscaling:DescribeAutoScalingInstances",
      "autoscaling:DescribeLaunchConfigurations",
      "autoscaling:DescribeScalingActivities",
      "autoscaling:DescribeTags",
      "ec2:DescribeImages",
      "ec2:DescribeInstanceTypes",
      "ec2:DescribeLaunchTemplateVersions",
      "ec2:GetInstanceTypesFromInstanceRequirements",
      "eks:DescribeNodegroup",
    ]
    resources = ["*"]
  }

  statement {
    sid = "ScaleOwnNodeGroupsOnly"
    actions = [
      "autoscaling:SetDesiredCapacity",
      "autoscaling:TerminateInstanceInAutoScalingGroup",
    ]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/k8s.io/cluster-autoscaler/${var.cluster_name}"
      values   = ["owned"]
    }
  }
}

# IAM role for Cluster Autoscaler.
module "irsa_cluster_autoscaler" {
  source = "../irsa-role"

  name              = "${var.name}-irsa-cluster-autoscaler"
  oidc_provider_arn = var.oidc_provider_arn
  oidc_issuer_url   = var.oidc_issuer_url
  service_accounts  = ["kube-system:cluster-autoscaler"]
  policy_json       = data.aws_iam_policy_document.cluster_autoscaler.json
  tags              = var.tags
}

# Cluster Autoscaler: adds nodes when pods cannot be scheduled and removes idle nodes,
# within the node group's min/max (10 to 24 in nonprod). Finds node groups by tag.
resource "helm_release" "cluster_autoscaler" {
  name       = "cluster-autoscaler"
  namespace  = "kube-system"
  repository = "https://kubernetes.github.io/autoscaler"
  chart      = "cluster-autoscaler"
  version    = var.chart_versions.cluster_autoscaler
  wait       = true
  timeout    = 600

  values = [yamlencode({
    awsRegion = local.region
    autoDiscovery = {
      clusterName = var.cluster_name
    }
    image = {
      tag = var.cluster_autoscaler_image_tag
    }
    rbac = {
      serviceAccount = {
        create = true
        name   = "cluster-autoscaler"
        annotations = {
          "eks.amazonaws.com/role-arn" = module.irsa_cluster_autoscaler.arn
        }
      }
    }
    extraArgs = {
      "balance-similar-node-groups"   = true          # spread nodes evenly across AZs
      "skip-nodes-with-system-pods"   = false         # allow scale-down of nodes running kube-system pods
      "skip-nodes-with-local-storage" = false         # allow scale-down of nodes with emptyDir pods
      "expander"                      = "least-waste" # pick the node group that wastes least CPU/memory
      "scale-down-unneeded-time"      = "10m"         # remove a node after 10 idle minutes
    }
  })]

  depends_on = [helm_release.metrics_server]
}

# ================================================================ External Secrets Operator
# External Secrets permissions: read only secrets under the environment's prefix
# (e.g. nextgen/nonprod/*), nothing else in Secrets Manager.
data "aws_iam_policy_document" "external_secrets" {
  statement {
    sid = "ReadNextGenSecrets"
    actions = [
      "secretsmanager:GetSecretValue",
      "secretsmanager:DescribeSecret",
      "secretsmanager:ListSecretVersionIds",
      "secretsmanager:GetResourcePolicy",
    ]
    resources = ["arn:${local.partition}:secretsmanager:${local.region}:${local.account_id}:secret:${var.secrets_manager_prefix}*"]
  }

  statement {
    sid       = "ListSecrets"
    actions   = ["secretsmanager:ListSecrets", "secretsmanager:BatchGetSecretValue"]
    resources = ["*"]
  }
}

# IAM role for External Secrets Operator.
module "irsa_external_secrets" {
  source = "../irsa-role"

  name              = "${var.name}-irsa-external-secrets"
  oidc_provider_arn = var.oidc_provider_arn
  oidc_issuer_url   = var.oidc_issuer_url
  service_accounts  = ["external-secrets:external-secrets"]
  policy_json       = data.aws_iam_policy_document.external_secrets.json
  tags              = var.tags
}

# External Secrets Operator: syncs secrets from AWS Secrets Manager into Kubernetes
# Secrets (DB passwords, API keys), so no secret is stored in Git or Helm values.
resource "helm_release" "external_secrets" {
  name             = "external-secrets"
  namespace        = "external-secrets"
  create_namespace = true
  repository       = "https://charts.external-secrets.io"
  chart            = "external-secrets"
  version          = var.chart_versions.external_secrets
  wait             = true
  timeout          = 600

  values = [yamlencode({
    installCRDs = true # install ExternalSecret / SecretStore resource types
    serviceAccount = {
      create = true
      name   = "external-secrets"
      annotations = {
        "eks.amazonaws.com/role-arn" = module.irsa_external_secrets.arn
      }
    }
  })]

  depends_on = [helm_release.aws_load_balancer_controller]
}

# ================================================================ metrics-server (needed by HPA)
# metrics-server: collects pod CPU/memory usage. Needed by the Horizontal Pod
# Autoscaler and by `kubectl top`.
resource "helm_release" "metrics_server" {
  name       = "metrics-server"
  namespace  = "kube-system"
  repository = "https://kubernetes-sigs.github.io/metrics-server"
  chart      = "metrics-server"
  version    = var.chart_versions.metrics_server
  wait       = true
  timeout    = 600

  values = [yamlencode({
    replicas = 2 # two metrics-server pods for availability
  })]
}
