# =============================================================================
# File   : modules/ecr/variables.tf
# Purpose: The INPUT SLOTS of the ecr module.
#
# HOW VALUES ARRIVE HERE:
#   The calling stack writes  module "ecr" { <slot name> = <value> }.
#   Each <slot name> must match a variable below. Inside this module the value
#   is then read as var.<slot name>.
#
#   Slot                   Filled by (live/global/me-central-1/ecr/main.tf)   Value today
#   ----                   -----------------------------------------------    -----------
#   repository_prefix      var.company                                       "nextgen"
#   repositories           var.repositories                                  25 names from tfvars
#   pull_account_ids       var.pull_account_ids                              []
#   tags                   local.tags                                        NextGen tags
#   replication_regions    var.replication_regions                           ["eu-south-1"]
#   untagged_expiry_days   (not passed -> default below)                     7
#   max_tagged_images      (not passed -> default below)                     100
#
# A slot WITHOUT a default is required: the stack must pass it or plan fails.
# =============================================================================

# REQUIRED. Used in main.tf: name = "${var.repository_prefix}/${each.value}"
variable "repository_prefix" {
  description = "Prefix for every repository, e.g. nextgen. Repositories are named <prefix>/<module>."
  type        = string
}

# REQUIRED. Used in main.tf: for_each = toset(var.repositories)
variable "repositories" {
  description = "Module names, lowercase, one repository each."
  type        = list(string)
}

# OPTIONAL (default 7). Used in main.tf: lifecycle rule 1 (untagged images).
variable "untagged_expiry_days" {
  description = "Delete untagged images after this many days."
  type        = number
  default     = 7
}

# OPTIONAL (default 100). Used in main.tf: lifecycle rule 2 (tagged images).
# Before prod: make sure a release still running in prod can't fall out of the newest N.
variable "max_tagged_images" {
  description = "Keep at most this many tagged images per repository."
  type        = number
  default     = 100
}

# OPTIONAL (default []). Used in main.tf: decides whether the cross-account
# pull policy is created at all (empty list = not created).
variable "pull_account_ids" {
  description = "Other AWS accounts (for example a future prod account) allowed to pull images."
  type        = list(string)
  default     = []
}

# OPTIONAL (default {}). Used in main.tf: merged into each repository's tags.
variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}

# OPTIONAL (default []). Used in main.tf: aws_ecr_replication_configuration.
# Regions that get a copy of every nextgen/* image, e.g. ["eu-south-1"] so the
# Italy clusters pull locally instead of across Regions.
variable "replication_regions" {
  description = "Other Regions in this account that receive a copy of every image pushed under the prefix."
  type        = list(string)
  default     = []
}
