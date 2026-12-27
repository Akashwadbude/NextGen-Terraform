# =============================================================================
# File   : live/nonprod/me-central-1/01-network/providers.tf
# Purpose: AWS provider for this stack. default_tags stamps the standard NextGen tags on every resource.
# =============================================================================

provider "aws" {
  region = var.region

  # Run as the nextgen-terraform role (from /bootstrap) when terraform_role_arn is set.
  dynamic "assume_role" {
    for_each = var.terraform_role_arn == null ? [] : [var.terraform_role_arn]
    content {
      role_arn     = assume_role.value
      session_name = "terraform"
    }
  }

  default_tags {
    tags = local.tags
  }
}
