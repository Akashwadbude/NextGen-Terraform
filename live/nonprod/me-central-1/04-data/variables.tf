# =============================================================================
# File   : live/nonprod/me-central-1/04-data/variables.tf
# Purpose: Data inputs for this stack; values are in terraform.tfvars.
# =============================================================================

variable "state_bucket" {
  description = "S3 bucket holding Terraform state."
  type        = string
}

variable "db_engine" {
  description = "RDS engine the application uses today, e.g. postgres or sqlserver-se."
  type        = string
}

variable "db_engine_version" {
  description = "Engine version."
  type        = string
}

variable "db_license_model" {
  description = "license-included for SQL Server or Oracle, null otherwise."
  type        = string
  default     = null
}

variable "db_port" {
  description = "Database port: 5432 PostgreSQL, 1433 SQL Server, 1521 Oracle, 3306 MySQL."
  type        = number
}

variable "databases" {
  description = "One RDS instance per environment."
  type = map(object({
    instance_class           = string
    allocated_storage_gb     = optional(number, 50)
    max_allocated_storage_gb = optional(number, 200)
    multi_az                 = optional(bool, false)
    backup_retention_days    = optional(number, 7)
  }))
}
