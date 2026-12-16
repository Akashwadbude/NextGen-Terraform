# =============================================================================
# File   : modules/vpc/variables.tf
# Purpose: Inputs of the vpc module: CIDRs, Availability Zones, NAT and endpoint options.
# =============================================================================

variable "name" {
  description = "Name prefix for every network resource, e.g. nextgen-nonprod-mec1."
  type        = string
}

variable "cidr_block" {
  description = "VPC CIDR. Must not overlap with other NextGen VPCs or on-premises ranges."
  type        = string
}

variable "azs" {
  description = "Availability Zones to spread subnets across (3 recommended)."
  type        = list(string)
}

variable "public_subnet_cidrs" {
  description = "One public subnet per AZ, for internet-facing load balancers and NAT gateways."
  type        = list(string)
}

variable "private_subnet_cidrs" {
  description = "One private subnet per AZ, for EKS nodes and pods. Keep them large (/19) because of prefix delegation."
  type        = list(string)
}

variable "database_subnet_cidrs" {
  description = "One isolated subnet per AZ, for RDS and EFS. No route to the internet."
  type        = list(string)
}

variable "single_nat_gateway" {
  description = "true = one shared NAT gateway (cheaper, for non-prod); false = one per AZ (highly available)."
  type        = bool
  default     = true
}

variable "cluster_name" {
  description = "EKS cluster that will use this VPC; used for subnet discovery tags."
  type        = string
}

variable "enable_flow_logs" {
  description = "Send VPC flow logs to CloudWatch Logs."
  type        = bool
  default     = true
}

variable "flow_log_retention_days" {
  description = "Days to keep VPC flow logs."
  type        = number
  default     = 30
}

variable "enable_vpc_endpoints" {
  description = "Create the S3 gateway endpoint and interface endpoints for ECR, STS, CloudWatch Logs and Secrets Manager, so node traffic to AWS stays off the NAT gateway."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Extra tags for every resource."
  type        = map(string)
  default     = {}
}
