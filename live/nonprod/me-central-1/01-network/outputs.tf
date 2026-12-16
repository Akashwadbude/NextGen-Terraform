# =============================================================================
# File   : live/nonprod/me-central-1/01-network/outputs.tf
# Purpose: Network outputs read by 02-eks, 03-platform and 04-data via terraform_remote_state.
# =============================================================================

output "vpc_id" {
  description = "VPC ID."
  value       = module.vpc.vpc_id
}

output "vpc_cidr_block" {
  description = "VPC CIDR."
  value       = module.vpc.vpc_cidr_block
}

output "public_subnet_ids" {
  description = "Public subnets."
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Private subnets."
  value       = module.vpc.private_subnet_ids
}

output "database_subnet_ids" {
  description = "Database subnets."
  value       = module.vpc.database_subnet_ids
}

output "nat_public_ips" {
  description = "NAT public IPs."
  value       = module.vpc.nat_public_ips
}
