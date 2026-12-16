# =============================================================================
# File   : live/nonprod/me-central-1/03-platform/variables.tf
# Purpose: Platform inputs for this stack; values are in terraform.tfvars.
# =============================================================================

variable "state_bucket" {
  description = "S3 bucket holding Terraform state."
  type        = string
}

variable "chart_versions" {
  description = "Pinned Helm chart versions for the platform add-ons."
  type = object({
    aws_load_balancer_controller = string
    cluster_autoscaler           = string
    external_secrets             = string
    metrics_server               = string
  })
}

variable "cluster_autoscaler_image_tag" {
  description = "Cluster Autoscaler image tag; minor version = cluster Kubernetes version."
  type        = string
}

variable "certificate_domain" {
  description = "Main certificate name, e.g. *.tt.cloud."
  type        = string
}

variable "certificate_sans" {
  description = "Extra certificate names."
  type        = list(string)
  default     = []
}

variable "route53_zone_id" {
  description = "Route 53 zone for DNS validation; null when DNS is managed outside AWS."
  type        = string
  default     = null
}
