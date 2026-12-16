# =============================================================================
# File   : modules/eks/versions.tf
# Purpose: Provider requirements for the eks module.
# =============================================================================

terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0"
    }
  }
}
