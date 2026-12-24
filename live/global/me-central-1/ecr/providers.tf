# =============================================================================
# File   : live/global/me-central-1/ecr/providers.tf
# Purpose: Connects Terraform to AWS for this stack.
#
# WHERE THE VALUES COME FROM:
#   var.region  -> declared in variables-common.tf, value "me-central-1" from terraform.tfvars
#   local.tags  -> built in variables-common.tf (locals block)
#
# NOTE: the module (modules/ecr) has NO provider block of its own. It silently
#       uses this provider, so the repositories are created in var.region.
# =============================================================================

provider "aws" {
  region = var.region # me-central-1 (UAE)

  # default_tags: stamped automatically on EVERY resource this stack creates,
  # including the 25 repositories made inside modules/ecr.
  default_tags {
    tags = local.tags
  }
}
