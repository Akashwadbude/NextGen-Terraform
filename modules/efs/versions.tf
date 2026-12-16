# =============================================================================
# File   : modules/efs/versions.tf
# Purpose: Provider requirements for the efs module.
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
