# =============================================================================
# File   : modules/monitoring/versions.tf
# Purpose: Providers this module needs. Configured by the calling stack (no provider block here).
# =============================================================================

terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = ">= 3.0"
    }
  }
}
