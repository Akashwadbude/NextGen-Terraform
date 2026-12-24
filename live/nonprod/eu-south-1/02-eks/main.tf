# =============================================================================
# File   : live/nonprod/eu-south-1/02-eks/main.tf
# Purpose: Stack 02-eks: the EU nonprod EKS cluster (qa-eu, uat-eu, uat-italy), its nodes and
#          who can access it, plus the IAM role Jenkins uses to push images and deploy.
# =============================================================================

# ---------------------------------------------------------------- Jenkins deployer role
# Trust policy: only the Jenkins agent roles listed in tfvars may assume the deployer role.
data "aws_iam_policy_document" "jenkins_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "AWS"
      identifiers = var.jenkins_agent_role_arns
    }
  }
}

# Deployer permissions: log in to ECR, push/pull only nextgen/* images, and look up
# the cluster endpoint. What it may do INSIDE the cluster is set by the access entry below.
data "aws_iam_policy_document" "jenkins" {
  statement {
    sid       = "EcrLogin"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "EcrPushPull"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:DescribeImages",
      "ecr:DescribeRepositories",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
    ]
    resources = ["arn:aws:ecr:${var.region}:${data.aws_caller_identity.current.account_id}:repository/${var.company}/*"]
  }

  statement {
    sid       = "DescribeCluster"
    actions   = ["eks:DescribeCluster"]
    resources = [module.eks.cluster_arn]
  }
}

# Jenkins deployer role (created only when Jenkins agent roles are given).
resource "aws_iam_role" "jenkins" {
  count = length(var.jenkins_agent_role_arns) > 0 ? 1 : 0

  name                 = "${local.name}-role-jenkins-deployer"
  assume_role_policy   = data.aws_iam_policy_document.jenkins_assume.json
  max_session_duration = 3600 # Jenkins credentials expire after 1 hour
}

# Attach the deployer permissions.
resource "aws_iam_role_policy" "jenkins" {
  count = length(var.jenkins_agent_role_arns) > 0 ? 1 : 0

  name   = "ecr-push-and-eks-deploy"
  role   = aws_iam_role.jenkins[0].id
  policy = data.aws_iam_policy_document.jenkins.json
}

# ---------------------------------------------------------------- cluster access
# Who gets into the cluster, and with what rights:
#   platform admins -> cluster admin everywhere
#   developers      -> read-only, only in this cluster's app_namespaces
#   Jenkins         -> edit (deploy), only in this cluster's app_namespaces
locals {
  eks_policy = "arn:aws:eks::aws:cluster-access-policy"

  admin_entries = {
    for i, arn in var.platform_admin_role_arns : "platform-admin-${i}" => {
      principal_arn     = arn
      policy_arn        = "${local.eks_policy}/AmazonEKSClusterAdminPolicy"
      access_scope_type = "cluster"
      namespaces        = []
    }
  }

  developer_entries = {
    for i, arn in var.developer_role_arns : "developer-${i}" => {
      principal_arn     = arn
      policy_arn        = "${local.eks_policy}/AmazonEKSViewPolicy"
      access_scope_type = "namespace"
      namespaces        = var.app_namespaces
    }
  }

  # Jenkins may deploy only into the application namespaces.
  jenkins_entries = length(var.jenkins_agent_role_arns) > 0 ? {
    jenkins-deployer = {
      principal_arn     = aws_iam_role.jenkins[0].arn
      policy_arn        = "${local.eks_policy}/AmazonEKSEditPolicy"
      access_scope_type = "namespace"
      namespaces        = var.app_namespaces
    }
  } : {}

  # Terraform's own role gets cluster admin, so 03-platform can install the Helm
  # charts (the cluster creator gets no automatic access). Don't also list this
  # role in platform_admin_role_arns: one principal can have only one access entry.
  terraform_entries = var.terraform_role_arn == null ? {} : {
    terraform = {
      principal_arn     = var.terraform_role_arn
      policy_arn        = "${local.eks_policy}/AmazonEKSClusterAdminPolicy"
      access_scope_type = "cluster"
      namespaces        = []
    }
  }
}

# ---------------------------------------------------------------- EKS
# The cluster, nodes and add-ons, built by modules/eks in the private subnets from 01-network.
module "eks" {
  source = "../../../../modules/eks"

  name                   = local.name
  kubernetes_version     = var.kubernetes_version
  vpc_id                 = local.network.vpc_id
  subnet_ids             = local.network.private_subnet_ids
  endpoint_public_access = var.endpoint_public_access
  public_access_cidrs    = var.public_access_cidrs
  api_allowed_cidrs      = var.api_allowed_cidrs
  node_groups            = var.node_groups
  addon_versions         = var.addon_versions
  access_entries         = merge(local.admin_entries, local.developer_entries, local.jenkins_entries, local.terraform_entries)
  log_retention_days     = 30
  tags                   = local.tags
}
