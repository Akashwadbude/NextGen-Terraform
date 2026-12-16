# =============================================================================
# File   : modules/rds/variables.tf
# Purpose: Inputs of the rds module: engine, size, network, backup and protection settings.
# =============================================================================

variable "identifier" {
  description = "DB instance identifier, e.g. nextgen-nonprod-mec1-rds-qa."
  type        = string
}

variable "engine" {
  description = "RDS engine: postgres, mysql, sqlserver-se, oracle-se2 and so on. Match what the application uses today."
  type        = string
}

variable "engine_version" {
  description = "Engine version, e.g. 17 for PostgreSQL."
  type        = string
}

variable "instance_class" {
  description = "Instance class, e.g. db.t4g.large."
  type        = string
}

variable "allocated_storage_gb" {
  description = "Initial storage in GB."
  type        = number
  default     = 50
}

variable "max_allocated_storage_gb" {
  description = "Storage autoscaling ceiling in GB."
  type        = number
  default     = 200
}

variable "port" {
  description = "Database port."
  type        = number
}

variable "master_username" {
  description = "Master user name. The password is generated and kept in Secrets Manager by RDS."
  type        = string
  default     = "nextgen_admin"
}

variable "license_model" {
  description = "License model; needed for SQL Server and Oracle (license-included), null for open-source engines."
  type        = string
  default     = null
}

variable "vpc_id" {
  description = "VPC ID."
  type        = string
}

variable "subnet_ids" {
  description = "Database subnets."
  type        = list(string)
}

variable "allowed_security_group_ids" {
  description = "Security groups (the EKS cluster SG) allowed to connect."
  type        = list(string)
}

variable "multi_az" {
  description = "Standby in a second AZ."
  type        = bool
  default     = false
}

variable "backup_retention_days" {
  description = "Automated backup retention."
  type        = number
  default     = 7
}

variable "deletion_protection" {
  description = "Block accidental deletion."
  type        = bool
  default     = true
}

variable "skip_final_snapshot" {
  description = "Skip the final snapshot on delete."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
