# =============================================================================
# File   : live/nonprod/me-central-1/03-platform/providers.tf
# Purpose: Providers for this stack: AWS, and Helm pointed at the EKS cluster.
# =============================================================================

# AWS provider with the standard NextGen tags.
provider "aws" {
  region = var.region

  default_tags {
    tags = local.tags
  }
}

# Helm connects to the cluster with a short-lived token from `aws eks get-token`,
# so whoever runs this stack needs a platform-admin access entry and network access
# to the private API endpoint (VPN or Jenkins inside the VPC).
provider "helm" {
  kubernetes = {
    host                   = local.eks.cluster_endpoint
    cluster_ca_certificate = base64decode(local.eks.cluster_certificate_authority_data)
    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", local.eks.cluster_name, "--region", var.region]
    }
  }
}
