# =============================================================================
# File   : live/nonprod/me-central-1/04-data/versions.tf
# Purpose: Terraform/provider versions and the remote-state key of stack 04-data.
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
    key = "nonprod/me-central-1/04-data/terraform.tfstate"
  }
}
