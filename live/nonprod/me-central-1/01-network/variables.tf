# =============================================================================
# File   : live/nonprod/me-central-1/01-network/variables.tf
# Purpose: Network inputs for this stack; values are in terraform.tfvars.
# =============================================================================

variable "vpc_cidr" {
  description = "VPC CIDR."
  type        = string
}

variable "azs" {
  description = "Availability Zones."
  type        = list(string)
}

variable "public_subnet_cidrs" {
  description = "Public subnets, one per AZ."
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "Private subnets for nodes and pods, one per AZ."
  type        = list(string)
}

variable "database_subnet_cidrs" {
  description = "Isolated database subnets, one per AZ."
  type        = list(string)
}

variable "single_nat_gateway" {
  description = "One NAT gateway for the whole VPC (non-prod cost saving)."
  type        = bool
  default     = true
}
