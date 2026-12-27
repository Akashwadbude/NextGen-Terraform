# =============================================================================
# File   : live/nonprod/me-central-1/05-observability/variables-common.tf
# Purpose: Common inputs (company, environment, Region) shared by every stack, and the
#          naming prefix and tags built from them.
# =============================================================================

# Naming and tagging inputs shared by every stack.
# Resource names follow <company>-<environment>-<region_code>-<component>,
# for example nextgen-nonprod-mec1-eks. See README.md.

variable "company" {
  description = "Company short name, lowercase. First part of every resource name."
  type        = string
  default     = "nextgen"
}

variable "environment" {
  description = "Environment tier: nonprod, preprod, prod or global."
  type        = string

  validation {
    condition     = contains(["nonprod", "preprod", "prod", "global"], var.environment)
    error_message = "environment must be nonprod, preprod, prod or global."
  }
}

variable "region" {
  description = "AWS Region."
  type        = string
}

variable "region_code" {
  description = "Short Region code used in names: mec1 = me-central-1, eus1 = eu-south-1."
  type        = string
}

variable "project" {
  description = "Application family, for the Project tag."
  type        = string
  default     = "tetsh-platform"
}

variable "owner" {
  description = "Team that owns the resources, for the Owner tag."
  type        = string
  default     = "devops"
}

variable "extra_tags" {
  description = "Any additional tags, e.g. CostCenter."
  type        = map(string)
  default     = {}
}

# Role Terraform assumes for this stack (created by /bootstrap, iam.tf).
# Value: terraform.tfvars. null = use the caller's own credentials (no assume).
# Used by: providers.tf (assume_role), data.tf (terraform_remote_state), and in
# 02-eks it also gets cluster-admin so 03-platform can install the Helm charts.
variable "terraform_role_arn" {
  description = "IAM role Terraform assumes (nextgen-terraform). null to use the caller's credentials."
  type        = string
  default     = null
}

locals {
  name = "${var.company}-${var.environment}-${var.region_code}"

  tags = merge({
    Company     = "NextGen"
    Environment = var.environment
    Project     = var.project
    Owner       = var.owner
    ManagedBy   = "terraform"
    Repository  = "NextGen-Terraform"
  }, var.extra_tags)
}
