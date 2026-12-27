# =============================================================================
# File   : live/nonprod/me-central-1/05-observability/data.tf
# Purpose: Reads the outputs of 01-network, 02-eks and 03-platform from remote state.
# =============================================================================

# Outputs of 01-network (VPC and subnet IDs), read from the S3 state bucket.
data "terraform_remote_state" "network" {
  backend = "s3"
  # assume_role: read the other stack's state as the nextgen-terraform role (when set).
  config = merge(
    {
      bucket = var.state_bucket
      key    = "nonprod/me-central-1/01-network/terraform.tfstate"
      region = var.region
    },
    var.terraform_role_arn == null ? {} : { assume_role = { role_arn = var.terraform_role_arn } },
  )
}

# Outputs of 02-eks (cluster name, endpoint, OIDC, security group).
data "terraform_remote_state" "eks" {
  backend = "s3"
  # assume_role: read the other stack's state as the nextgen-terraform role (when set).
  config = merge(
    {
      bucket = var.state_bucket
      key    = "nonprod/me-central-1/02-eks/terraform.tfstate"
      region = var.region
    },
    var.terraform_role_arn == null ? {} : { assume_role = { role_arn = var.terraform_role_arn } },
  )
}

# Outputs of 03-platform (ACM certificate for the Grafana Ingress).
data "terraform_remote_state" "platform" {
  backend = "s3"
  # assume_role: read the other stack's state as the nextgen-terraform role (when set).
  config = merge(
    {
      bucket = var.state_bucket
      key    = "nonprod/me-central-1/03-platform/terraform.tfstate"
      region = var.region
    },
    var.terraform_role_arn == null ? {} : { assume_role = { role_arn = var.terraform_role_arn } },
  )
}

# Short names for the outputs above.
locals {
  network  = data.terraform_remote_state.network.outputs
  eks      = data.terraform_remote_state.eks.outputs
  platform = data.terraform_remote_state.platform.outputs
}
