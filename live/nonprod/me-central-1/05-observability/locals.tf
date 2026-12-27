# =============================================================================
# File   : live/nonprod/me-central-1/05-observability/locals.tf
# Purpose: Local values (names, tags and other computed values) used in this folder.
# =============================================================================

# Short names for the remote-state outputs read in data.tf.
locals {
  network  = data.terraform_remote_state.network.outputs
  eks      = data.terraform_remote_state.eks.outputs
  platform = data.terraform_remote_state.platform.outputs
}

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
