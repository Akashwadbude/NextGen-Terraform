# =============================================================================
# File   : modules/irsa-role/variables.tf
# Purpose: Inputs of the irsa-role module: which service accounts may use the role, and its permissions.
# =============================================================================

variable "name" {
  description = "IAM role name, e.g. nextgen-nonprod-mec1-irsa-external-secrets."
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN of the EKS cluster's IAM OIDC provider."
  type        = string
}

variable "oidc_issuer_url" {
  description = "Issuer URL of the EKS cluster, with or without https://."
  type        = string
}

variable "service_accounts" {
  description = "Kubernetes service accounts allowed to assume the role, as namespace:name."
  type        = list(string)
}

variable "policy_json" {
  description = "Optional inline policy document for the role."
  type        = string
  default     = null
}

variable "managed_policy_arns" {
  description = "AWS managed or customer managed policies to attach."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
