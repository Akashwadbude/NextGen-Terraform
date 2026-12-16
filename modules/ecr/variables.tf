# =============================================================================
# File   : modules/ecr/variables.tf
# Purpose: Inputs of the ecr module: repository names, retention and cross-account pull.
# =============================================================================

variable "repository_prefix" {
  description = "Prefix for every repository, e.g. nextgen. Repositories are named <prefix>/<module>."
  type        = string
}

variable "repositories" {
  description = "Module names, lowercase, one repository each."
  type        = list(string)
}

variable "untagged_expiry_days" {
  description = "Delete untagged images after this many days."
  type        = number
  default     = 7
}

variable "max_tagged_images" {
  description = "Keep at most this many tagged images per repository."
  type        = number
  default     = 100
}

variable "pull_account_ids" {
  description = "Other AWS accounts (for example a future prod account) allowed to pull images."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
