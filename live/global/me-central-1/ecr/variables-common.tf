# =============================================================================
# File   : live/global/me-central-1/ecr/variables-common.tf
# Purpose: Common inputs shared by every stack (company, environment, Region), and
#          the naming prefix and tags built from them. Same file in every stack.
#
# HOW A VARIABLE GETS ITS VALUE (Terraform checks in this order, last wins):
#   1. "default" written in the variable block below
#   2. terraform.tfvars in this folder (loaded automatically)
#   3. -var on the command line
#   A variable with no default MUST be set in terraform.tfvars, or plan fails.
#
# IN THIS STACK:
#   company     -> default "nextgen"      (not in tfvars)
#   environment -> "global"               (terraform.tfvars)
#   region      -> "me-central-1"         (terraform.tfvars)
#   region_code -> "mec1"                 (terraform.tfvars)
#   project     -> default "tetsh-platform"
#   owner       -> default "devops"
#   extra_tags  -> default {} (empty)
#   terraform_role_arn -> "arn:...:role/nextgen-terraform" (terraform.tfvars)
# =============================================================================

# Used by: main.tf -> module "ecr" { repository_prefix = var.company }
#          so every repository is named "nextgen/<module>".
variable "company" {
  description = "Company short name, lowercase. First part of every resource name."
  type        = string
  default     = "nextgen"
}

# Used by: local.tags below (the Environment tag). Value "global" from terraform.tfvars.
variable "environment" {
  description = "Environment tier: nonprod, preprod, prod or global."
  type        = string

  # Stops a typo such as "prd": plan fails with the message below.
  validation {
    condition     = contains(["nonprod", "preprod", "prod", "global"], var.environment)
    error_message = "environment must be nonprod, preprod, prod or global."
  }
}

# Used by: providers.tf -> provider "aws" { region = var.region }
variable "region" {
  description = "AWS Region."
  type        = string
}

# Used by: local.name below. Value "mec1" from terraform.tfvars.
variable "region_code" {
  description = "Short Region code used in names: mec1 = me-central-1, eus1 = eu-south-1."
  type        = string
}

# Used by: local.tags (Project tag).
variable "project" {
  description = "Application family, for the Project tag."
  type        = string
  default     = "tetsh-platform"
}

# Used by: local.tags (Owner tag).
variable "owner" {
  description = "Team that owns the resources, for the Owner tag."
  type        = string
  default     = "devops"
}

# Used by: local.tags. Add e.g. { CostCenter = "1234" } in terraform.tfvars.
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
  # Naming prefix "nextgen-global-mec1". Shared file, so it exists here too, but the
  # ECR stack does not use it: repositories are named "nextgen/<module>" instead.
  name = "${var.company}-${var.environment}-${var.region_code}"

  # Tags for every resource. Used by:
  #   providers.tf -> default_tags { tags = local.tags }
  #   main.tf      -> module "ecr" { tags = local.tags }
  tags = merge({
    Company     = "NextGen"
    Environment = var.environment # "global"
    Project     = var.project     # "tetsh-platform"
    Owner       = var.owner       # "devops"
    ManagedBy   = "terraform"
    Repository  = "NextGen-Terraform"
  }, var.extra_tags)
}
