# =============================================================================
# File   : modules/vpc/locals.tf
# Purpose: Local values (names, tags and other computed values) used in this folder.
# =============================================================================

# How many AZs we use, and 1 NAT gateway (cheap) or one per AZ (highly available).
locals {
  az_count  = length(var.azs)
  nat_count = var.single_nat_gateway ? 1 : local.az_count
}

locals {
  interface_endpoints = var.enable_vpc_endpoints ? toset(["ecr.api", "ecr.dkr", "sts", "logs", "secretsmanager"]) : toset([])
}
