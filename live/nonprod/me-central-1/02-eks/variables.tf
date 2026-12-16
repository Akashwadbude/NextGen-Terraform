# =============================================================================
# File   : live/nonprod/me-central-1/02-eks/variables.tf
# Purpose: EKS inputs for this stack; values are in terraform.tfvars.
# =============================================================================

variable "state_bucket" {
  description = "S3 bucket holding Terraform state (same as backend.hcl)."
  type        = string
}

variable "kubernetes_version" {
  description = "EKS version. Check what EKS offers with: aws eks describe-cluster-versions."
  type        = string
}

variable "endpoint_public_access" {
  description = "Public Kubernetes API endpoint."
  type        = bool
  default     = false
}

variable "public_access_cidrs" {
  description = "CIDRs allowed to the public endpoint, when enabled."
  type        = list(string)
  default     = []
}

variable "api_allowed_cidrs" {
  description = "VPN, Jenkins and bastion CIDRs allowed to the private API endpoint."
  type        = list(string)
  default     = []
}

variable "node_groups" {
  description = "Managed node groups."
  type = map(object({
    instance_types = list(string)
    capacity_type  = optional(string, "ON_DEMAND")
    min_size       = number
    max_size       = number
    desired_size   = number
    disk_size_gb   = optional(number, 100)
    max_pods       = optional(number, 110)
    labels         = optional(map(string), {})
    taints = optional(list(object({
      key    = string
      value  = optional(string)
      effect = string
    })), [])
  }))
}

variable "addon_versions" {
  description = "Optional pinned EKS add-on versions."
  type        = map(string)
  default     = {}
}

variable "platform_admin_role_arns" {
  description = "IAM roles (for example the SSO DevOps role) with full cluster admin. The cluster creator gets no automatic access, so at least one is required."
  type        = list(string)

  validation {
    condition     = length(var.platform_admin_role_arns) > 0
    error_message = "Add at least one platform admin role ARN, or nobody can manage the cluster."
  }
}

variable "developer_role_arns" {
  description = "IAM roles with read-only access to the application namespaces."
  type        = list(string)
  default     = []
}

variable "jenkins_agent_role_arns" {
  description = "IAM roles of the Jenkins agents allowed to assume the deployer role."
  type        = list(string)
  default     = []
}

variable "app_namespaces" {
  description = "Application namespaces: one per environment and BU."
  type        = list(string)
}
