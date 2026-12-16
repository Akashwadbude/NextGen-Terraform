# =============================================================================
# File   : modules/ecr/versions.tf
# Purpose: Provider requirements for the ecr module.
#
# A module only says WHICH provider it needs. It has no provider "aws" { } block:
# it uses the provider of the stack that calls it
# (live/global/me-central-1/ecr/providers.tf), so the Region and default tags
# come from there.
# =============================================================================

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0" # loose on purpose: the calling stack pins the exact range (~> 6.0)
    }
  }
}
