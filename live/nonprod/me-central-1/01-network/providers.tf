# =============================================================================
# File   : live/nonprod/me-central-1/01-network/providers.tf
# Purpose: AWS provider for this stack. default_tags stamps the standard NextGen tags on every resource.
# =============================================================================

provider "aws" {
  region = var.region

  default_tags {
    tags = local.tags
  }
}
