# =============================================================================
# File   : modules/rds/versions.tf
# Purpose: Provider requirements for the rds module.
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
