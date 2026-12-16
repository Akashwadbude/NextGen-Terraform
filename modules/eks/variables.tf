# =============================================================================
# File   : modules/eks/variables.tf
# Purpose: Inputs of the eks module: version, network, node groups, add-on versions, access.
# =============================================================================

variable "name" {
  description = "Name prefix, e.g. nextgen-nonprod-mec1. The cluster is named <name>-eks."
  type        = string
}

variable "kubernetes_version" {
  description = "EKS Kubernetes version, e.g. 1.35."
  type        = string
}

variable "vpc_id" {
  description = "VPC the cluster runs in."
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets for the control plane ENIs and the worker nodes."
  type        = list(string)
}

variable "endpoint_public_access" {
  description = "Expose the Kubernetes API endpoint publicly. Keep false and reach it over VPN or from Jenkins inside the VPC."
  type        = bool
  default     = false
}

variable "public_access_cidrs" {
  description = "CIDRs allowed to reach the public API endpoint, when it is enabled."
  type        = list(string)
  default     = []
}

variable "api_allowed_cidrs" {
  description = "CIDRs (VPN, Jenkins, bastion) allowed to reach the private API endpoint on 443."
  type        = list(string)
  default     = []
}

variable "service_ipv4_cidr" {
  description = "CIDR for Kubernetes Service IPs. Must not overlap with the VPC."
  type        = string
  default     = "172.20.0.0/16"
}

variable "cluster_log_types" {
  description = "Control plane logs sent to CloudWatch."
  type        = list(string)
  default     = ["api", "audit", "authenticator", "controllerManager", "scheduler"]
}

variable "log_retention_days" {
  description = "Days to keep control plane logs."
  type        = number
  default     = 30
}

variable "node_groups" {
  description = "Managed node groups, keyed by a short name such as general."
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
  description = "Pin EKS add-on versions by name. Missing names use the default version for the cluster's Kubernetes version."
  type        = map(string)
  default     = {}
}

variable "access_entries" {
  description = "IAM principals given access to the cluster. access_scope_type is cluster or namespace."
  type = map(object({
    principal_arn     = string
    policy_arn        = string
    access_scope_type = optional(string, "cluster")
    namespaces        = optional(list(string), [])
  }))
  default = {}
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
