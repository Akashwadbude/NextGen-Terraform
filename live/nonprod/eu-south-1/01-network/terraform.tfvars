# =============================================================================
# File   : live/nonprod/eu-south-1/01-network/terraform.tfvars
# Purpose: Values for 01-network: VPC CIDR, Availability Zones and subnet ranges.
#          Edit the values marked below before the first apply.
# =============================================================================

environment = "nonprod"
region      = "eu-south-1"
region_code = "eus1"

# Role Terraform assumes (output terraform_role_arn of /bootstrap).
terraform_role_arn = "arn:aws:iam::123456789012:role/nextgen-terraform"

# Check with the network team that 10.21.0.0/16 is free (no overlap with
# other VPCs, VPN or on-premises ranges) before applying.
vpc_cidr = "10.21.0.0/16" # next to 10.20.0.0/16 (UAE nonprod); must not overlap, they may be peered later
azs      = ["eu-south-1a", "eu-south-1b", "eu-south-1c"]

# /19 private subnets: prefix delegation hands out IPs in /28 blocks.
private_subnet_cidrs  = ["10.21.0.0/19", "10.21.32.0/19", "10.21.64.0/19"]
public_subnet_cidrs   = ["10.21.96.0/24", "10.21.97.0/24", "10.21.98.0/24"]
database_subnet_cidrs = ["10.21.100.0/24", "10.21.101.0/24", "10.21.102.0/24"]

single_nat_gateway = true
