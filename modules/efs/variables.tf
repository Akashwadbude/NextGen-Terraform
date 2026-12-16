# =============================================================================
# File   : modules/efs/variables.tf
# Purpose: Inputs of the efs module: network, allowed clients and access points.
# =============================================================================

variable "name" {
  description = "File system name, e.g. nextgen-nonprod-mec1-efs."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID."
  type        = string
}

variable "subnet_ids" {
  description = "One subnet per AZ for mount targets."
  type        = list(string)
}

variable "allowed_security_group_ids" {
  description = "Security groups (the EKS cluster SG) allowed to mount over NFS."
  type        = list(string)
}

variable "access_points" {
  description = "Access points keyed by name, each with its own root directory, e.g. dev = /dev."
  type = map(object({
    path = string
    uid  = optional(number, 1000)
    gid  = optional(number, 1000)
  }))
  default = {}
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
