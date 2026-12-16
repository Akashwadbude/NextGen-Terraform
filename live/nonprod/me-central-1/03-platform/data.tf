# =============================================================================
# File   : live/nonprod/me-central-1/03-platform/data.tf
# Purpose: Reads the outputs of 01-network and 02-eks from remote state.
# =============================================================================

# Outputs of 01-network (VPC and subnet IDs), read from the S3 state bucket.
data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "nonprod/me-central-1/01-network/terraform.tfstate"
    region = var.region
  }
}

# Outputs of 02-eks (cluster name, endpoint, OIDC, security group).
data "terraform_remote_state" "eks" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "nonprod/me-central-1/02-eks/terraform.tfstate"
    region = var.region
  }
}

# Short names for the outputs above.
locals {
  network = data.terraform_remote_state.network.outputs
  eks     = data.terraform_remote_state.eks.outputs
}
