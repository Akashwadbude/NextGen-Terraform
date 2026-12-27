# =============================================================================
# File   : modules/incident-assistant/versions.tf
# Purpose: Providers this module needs. Configured by the calling stack.
# =============================================================================

terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = ">= 2.4"
    }
  }
}
