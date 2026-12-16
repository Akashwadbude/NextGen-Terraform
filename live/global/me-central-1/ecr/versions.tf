# =============================================================================
# File   : live/global/me-central-1/ecr/versions.tf
# Purpose: Terraform/provider versions and the remote-state key of the global ECR stack.
# =============================================================================

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # bucket, region, encryption and locking come from ../backend.hcl:
  #   terraform init -backend-config=../backend.hcl
  backend "s3" {
    key = "global/me-central-1/ecr/terraform.tfstate"
  }
}
