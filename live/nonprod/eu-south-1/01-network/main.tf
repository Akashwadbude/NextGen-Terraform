# =============================================================================
# File   : live/nonprod/eu-south-1/01-network/main.tf
# Purpose: Stack 01-network: the nonprod VPC in eu-south-1 (Milan) (apply first).
# =============================================================================

# Build the VPC with modules/vpc. CIDRs and AZs come from terraform.tfvars.
# Subnets are tagged for the cluster name so the ALB controller can find them.
module "vpc" {
  source = "../../../../modules/vpc"

  name                  = local.name
  cidr_block            = var.vpc_cidr
  azs                   = var.azs
  public_subnet_cidrs   = var.public_subnet_cidrs
  private_subnet_cidrs  = var.private_subnet_cidrs
  database_subnet_cidrs = var.database_subnet_cidrs
  single_nat_gateway    = var.single_nat_gateway
  cluster_name          = "${local.name}-eks"
  enable_flow_logs      = true
  enable_vpc_endpoints  = true
  tags                  = local.tags
}
