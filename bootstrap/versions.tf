# =============================================================================
# File   : bootstrap/versions.tf
# Purpose: Terraform and AWS provider versions for the bootstrap stack.
#          Bootstrap keeps its state locally because it creates the remote-state bucket itself.
# =============================================================================

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Bootstrap keeps local state on purpose: it creates the bucket every other
  # stack stores its state in. Keep terraform.tfstate from this folder safe
  # (or migrate it into the bucket after the first apply).
}
