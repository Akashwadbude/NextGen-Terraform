# =============================================================================
# File   : live/nonprod/me-central-1/02-eks/data.tf
# Purpose: Reads the account ID and the 01-network outputs (VPC and subnet IDs).
# =============================================================================

# Current AWS account ID, used in IAM ARNs.
data "aws_caller_identity" "current" {}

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

# Short names for the outputs above.
locals {
  network = data.terraform_remote_state.network.outputs
}
