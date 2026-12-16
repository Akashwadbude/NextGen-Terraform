# =============================================================================
# File   : modules/eks/main.tf
# Purpose: EKS module, part 1: the control plane.
#          KMS key for secrets, control-plane logs, cluster IAM role, the EKS cluster,
#          API firewall rules, the OIDC provider for IRSA, and who may access the cluster.
# =============================================================================

# AWS partition (aws, aws-cn, ...) used to build managed policy ARNs.
data "aws_partition" "current" {}

# The cluster is always named <prefix>-eks, e.g. nextgen-nonprod-mec1-eks.
locals {
  cluster_name = "${var.name}-eks"
  partition    = data.aws_partition.current.partition
}

# ---------------------------------------------------------------- encryption
# KMS key that encrypts Kubernetes Secrets at rest inside the control plane (etcd).
resource "aws_kms_key" "eks" {
  description             = "Encrypts Kubernetes secrets in ${local.cluster_name}"
  deletion_window_in_days = 30
  enable_key_rotation     = true # yearly automatic key rotation
  tags                    = merge(var.tags, { Name = "${var.name}-kms-eks" })
}

# Readable alias for the key: alias/<prefix>-eks.
resource "aws_kms_alias" "eks" {
  name          = "alias/${var.name}-eks"
  target_key_id = aws_kms_key.eks.key_id
}

# Log group for control-plane logs. Created by Terraform (not EKS) so retention is controlled.
resource "aws_cloudwatch_log_group" "cluster" {
  name              = "/aws/eks/${local.cluster_name}/cluster"
  retention_in_days = var.log_retention_days
  tags              = var.tags
}

# ---------------------------------------------------------------- cluster role
# Trust policy: only the EKS service may assume the cluster role.
data "aws_iam_policy_document" "cluster_assume" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "Service"
      identifiers = ["eks.amazonaws.com"]
    }
  }
}

# IAM role the EKS control plane uses to manage AWS resources (ENIs, security groups).
resource "aws_iam_role" "cluster" {
  name               = "${var.name}-role-eks-cluster"
  assume_role_policy = data.aws_iam_policy_document.cluster_assume.json
  tags               = var.tags
}

# AWS-managed permissions the control plane needs.
resource "aws_iam_role_policy_attachment" "cluster" {
  role       = aws_iam_role.cluster.name
  policy_arn = "arn:${local.partition}:iam::aws:policy/AmazonEKSClusterPolicy"
}

# ---------------------------------------------------------------- cluster
# The EKS control plane (managed by AWS across 3 AZs).
resource "aws_eks_cluster" "this" {
  name                          = local.cluster_name
  version                       = var.kubernetes_version
  role_arn                      = aws_iam_role.cluster.arn
  enabled_cluster_log_types     = var.cluster_log_types
  bootstrap_self_managed_addons = false # we install CNI/kube-proxy/CoreDNS as managed add-ons instead

  vpc_config {
    subnet_ids              = var.subnet_ids
    endpoint_private_access = true                                                        # API reachable from inside the VPC
    endpoint_public_access  = var.endpoint_public_access                                  # false = no public API endpoint
    public_access_cidrs     = var.endpoint_public_access ? var.public_access_cidrs : null # false = no public API endpoint
  }

  access_config {
    authentication_mode                         = "API" # access entries only, no aws-auth ConfigMap
    bootstrap_cluster_creator_admin_permissions = false # no hidden admin for whoever ran terraform
  }

  encryption_config {
    resources = ["secrets"] # envelope-encrypt Kubernetes Secrets with our KMS key
    provider {
      key_arn = aws_kms_key.eks.arn
    }
  }

  kubernetes_network_config {
    ip_family         = "ipv4"
    service_ipv4_cidr = var.service_ipv4_cidr # ClusterIP range, must not overlap the VPC
  }

  upgrade_policy {
    support_type = "STANDARD" # STANDARD = no paid extended support; upgrade on time
  }

  tags = merge(var.tags, { Name = local.cluster_name })

  depends_on = [
    aws_iam_role_policy_attachment.cluster,
    aws_cloudwatch_log_group.cluster,
  ]
}

# Allow the VPN, Jenkins and bastion networks to reach the private Kubernetes API on 443.
resource "aws_vpc_security_group_ingress_rule" "api" {
  for_each = toset(var.api_allowed_cidrs)

  security_group_id = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
  description       = "Kubernetes API from ${each.value}"
  cidr_ipv4         = each.value
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}

# ---------------------------------------------------------------- OIDC for IRSA
# OIDC provider: lets IAM trust tokens issued by this cluster. This is what makes
# IRSA work (pods assuming IAM roles through their service account).
resource "aws_iam_openid_connect_provider" "this" {
  url            = aws_eks_cluster.this.identity[0].oidc[0].issuer
  client_id_list = ["sts.amazonaws.com"]
  tags           = merge(var.tags, { Name = "${var.name}-oidc-eks" })
}

# ---------------------------------------------------------------- access entries
# Access entries: register each IAM role (admins, developers, Jenkins) with the cluster.
# Replaces the old aws-auth ConfigMap.
resource "aws_eks_access_entry" "this" {
  for_each = var.access_entries

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = each.value.principal_arn
  type          = "STANDARD"
  tags          = var.tags
}

# Give each registered role its permission set (admin / edit / view), either for the
# whole cluster or only for the listed namespaces.
resource "aws_eks_access_policy_association" "this" {
  for_each = var.access_entries

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = each.value.principal_arn
  policy_arn    = each.value.policy_arn

  access_scope {
    type       = each.value.access_scope_type
    namespaces = each.value.access_scope_type == "namespace" ? each.value.namespaces : null
  }

  depends_on = [aws_eks_access_entry.this]
}
