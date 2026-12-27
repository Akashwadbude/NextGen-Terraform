# =============================================================================
# File   : live/nonprod/me-central-1/01-network/locals.tf
# Purpose: Local values (names, tags and other computed values) used in this folder.
# =============================================================================

# Naming prefix and tags for every resource in this stack (inputs: variables-common.tf).
locals {
  name = "${var.company}-${var.environment}-${var.region_code}"

  tags = merge({
    Company     = "NextGen"
    Environment = var.environment
    Project     = var.project
    Owner       = var.owner
    ManagedBy   = "terraform"
    Repository  = "NextGen-Terraform"
  }, var.extra_tags)
}
