# =============================================================================
# File   : live/nonprod/me-central-1/02-eks/locals.tf
# Purpose: Local values (names, tags and other computed values) used in this folder.
# =============================================================================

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

# Short names for the remote-state outputs read in data.tf.
locals {
  network = data.terraform_remote_state.network.outputs
}

# Naming prefix and tags for every resource in this stack (inputs: variables-common.tf).
locals {
  name = "${var.company}-${var.environment}-${var.region_code}"

  tags = merge({
    Company     = "NextGen"
    Environment = var.environment
    Project     = var.project
    Owner       = var.owner
    ManagedBy   = "terraform"
    Repository  = "NextGen-Terraform"
  }, var.extra_tags)
}
