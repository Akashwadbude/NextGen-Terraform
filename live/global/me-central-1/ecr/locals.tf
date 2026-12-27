# =============================================================================
# File   : live/global/me-central-1/ecr/locals.tf
# Purpose: Local values (names, tags and other computed values) used in this folder.
# =============================================================================

locals {
  # Naming prefix "nextgen-global-mec1". Shared file, so it exists here too, but the
  # ECR stack does not use it: repositories are named "nextgen/<module>" instead.
  name = "${var.company}-${var.environment}-${var.region_code}"

  # Tags for every resource. Used by:
  #   providers.tf -> default_tags { tags = local.tags }
  #   main.tf      -> module "ecr" { tags = local.tags }
  tags = merge({
    Company     = "NextGen"
    Environment = var.environment # "global"
    Project     = var.project     # "tetsh-platform"
    Owner       = var.owner       # "devops"
    ManagedBy   = "terraform"
    Repository  = "NextGen-Terraform"
  }, var.extra_tags)
}
