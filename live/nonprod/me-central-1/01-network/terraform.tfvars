# =============================================================================
# File   : live/nonprod/me-central-1/01-network/terraform.tfvars
# Purpose: Values for 01-network: VPC CIDR, Availability Zones and subnet ranges.
#          Edit the values marked below before the first apply.
# =============================================================================

environment = "nonprod"
region      = "me-central-1"
region_code = "mec1"

# Role Terraform assumes (output terraform_role_arn of /bootstrap).
terraform_role_arn = "arn:aws:iam::123456789012:role/nextgen-terraform"

# Check with the network team that 10.20.0.0/16 is free (no overlap with
# other VPCs, VPN or on-premises ranges) before applying.
vpc_cidr = "10.20.0.0/16"
azs      = ["me-central-1a", "me-central-1b", "me-central-1c"]

# /19 private subnets: prefix delegation hands out IPs in /28 blocks.
private_subnet_cidrs  = ["10.20.0.0/19", "10.20.32.0/19", "10.20.64.0/19"]
public_subnet_cidrs   = ["10.20.96.0/24", "10.20.97.0/24", "10.20.98.0/24"]
database_subnet_cidrs = ["10.20.100.0/24", "10.20.101.0/24", "10.20.102.0/24"]

single_nat_gateway = true
