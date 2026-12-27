# =============================================================================
# File   : live/nonprod/me-central-1/05-observability/variables.tf
# Purpose: Inputs of 05-observability. Values: terraform.tfvars in this folder.
# =============================================================================

variable "state_bucket" {
  description = "S3 bucket holding Terraform state."
  type        = string
}

variable "kube_prometheus_stack_version" {
  description = "Pinned kube-prometheus-stack chart version."
  type        = string
}

variable "grafana_hostname" {
  description = "Grafana hostname on an internal ALB. null = no Ingress (kubectl port-forward)."
  type        = string
  default     = null
}

variable "environment_label" {
  description = "Label at the start of each incident email subject."
  type        = string
}

variable "bedrock_region" {
  description = "Region the incident assistant calls Amazon Bedrock in."
  type        = string
}

variable "bedrock_model_id" {
  description = "Bedrock model or inference profile ID used for the analysis."
  type        = string
}

variable "bedrock_fallback_model_id" {
  description = "Bedrock model ID retried when the main model declines a request."
  type        = string
}

variable "alert_sender_email" {
  description = "SES sender address of the incident emails."
  type        = string
}

variable "alert_recipient_emails" {
  description = "Who receives the incident emails."
  type        = list(string)
}
