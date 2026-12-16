# =============================================================================
# File   : live/global/me-central-1/ecr/versions.tf
# Purpose: Which Terraform and AWS provider versions this stack needs, and the
#          NAME of its state file in S3.
#
# HOW IT CONNECTS:
#   backend "s3" below holds only the "key" (the file name inside the bucket).
#   The bucket, Region, encryption and locking come from ../backend.hcl, given at
#   init time:  terraform init -backend-config=../backend.hcl
# =============================================================================

terraform {
  # Terraform 1.10+ is needed for use_lockfile (S3-native state locking, no DynamoDB).
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws" # downloaded by "terraform init" from the Terraform registry
      version = "~> 6.0"        # any 6.x release, never 7.0
    }
  }

  backend "s3" {
    # Unique per stack. No other stack reads this state: ECR's consumers are
    # Jenkins (docker push) and Helm (image pull), not other Terraform stacks.
    key = "global/me-central-1/ecr/terraform.tfstate"
  }
}
