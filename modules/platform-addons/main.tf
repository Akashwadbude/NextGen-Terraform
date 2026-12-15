data "aws_region" "current" {}
data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

locals {
  region     = data.aws_region.current.region
  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition
}

# ================================================================ AWS Load Balancer Controller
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
    replicaCount = 2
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

module "irsa_cluster_autoscaler" {
  source = "../irsa-role"

  name              = "${var.name}-irsa-cluster-autoscaler"
  oidc_provider_arn = var.oidc_provider_arn
  oidc_issuer_url   = var.oidc_issuer_url
  service_accounts  = ["kube-system:cluster-autoscaler"]
  policy_json       = data.aws_iam_policy_document.cluster_autoscaler.json
  tags              = var.tags
}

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
      "balance-similar-node-groups"   = true
      "skip-nodes-with-system-pods"   = false
      "skip-nodes-with-local-storage" = false
      "expander"                      = "least-waste"
      "scale-down-unneeded-time"      = "10m"
    }
  })]

  depends_on = [helm_release.metrics_server]
}

# ================================================================ External Secrets Operator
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

module "irsa_external_secrets" {
  source = "../irsa-role"

  name              = "${var.name}-irsa-external-secrets"
  oidc_provider_arn = var.oidc_provider_arn
  oidc_issuer_url   = var.oidc_issuer_url
  service_accounts  = ["external-secrets:external-secrets"]
  policy_json       = data.aws_iam_policy_document.external_secrets.json
  tags              = var.tags
}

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
    installCRDs = true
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
resource "helm_release" "metrics_server" {
  name       = "metrics-server"
  namespace  = "kube-system"
  repository = "https://kubernetes-sigs.github.io/metrics-server"
  chart      = "metrics-server"
  version    = var.chart_versions.metrics_server
  wait       = true
  timeout    = 600

  values = [yamlencode({
    replicas = 2
  })]
}
