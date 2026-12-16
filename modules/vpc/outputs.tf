# =============================================================================
# File   : modules/vpc/outputs.tf
# Purpose: Values other stacks need from the network: VPC ID and subnet IDs.
# =============================================================================

output "vpc_id" {
  description = "VPC ID."
  value       = aws_vpc.this.id
}

output "vpc_cidr_block" {
  description = "VPC CIDR."
  value       = aws_vpc.this.cidr_block
}

output "public_subnet_ids" {
  description = "Public subnet IDs, one per AZ."
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "Private subnet IDs for EKS nodes and pods."
  value       = aws_subnet.private[*].id
}

output "database_subnet_ids" {
  description = "Isolated subnet IDs for RDS and EFS."
  value       = aws_subnet.database[*].id
}

output "nat_public_ips" {
  description = "Public IPs of the NAT gateways; give these to partners who allow-list NextGen traffic."
  value       = aws_eip.nat[*].public_ip
}
