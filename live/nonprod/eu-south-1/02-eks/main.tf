# =============================================================================
# File   : live/nonprod/eu-south-1/02-eks/main.tf
# Purpose: Stack 02-eks: the EU nonprod EKS cluster (qa-eu, uat-eu, uat-italy), its nodes and
#          who can access it, plus the IAM role Jenkins uses to push images and deploy.
# =============================================================================

# ---------------------------------------------------------------- Jenkins deployer role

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
