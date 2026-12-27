# =============================================================================
# File   : modules/incident-assistant/variables.tf
# Purpose: Inputs of the incident-assistant module.
#          Values come from live/<env>/<region>/05-observability/main.tf.
# =============================================================================

variable "name" {
  description = "Name prefix, e.g. nextgen-nonprod-mec1."
  type        = string
}

variable "environment_label" {
  description = "Short label at the start of each email subject, e.g. nonprod-uae."
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster the Lambda reads pods, logs and events from."
  type        = string
}

variable "cluster_security_group_id" {
  description = "EKS cluster security group; the Lambda gets HTTPS access to the API through it."
  type        = string
}

variable "app_namespaces" {
  description = "Namespaces the Lambda may read (AmazonEKSViewPolicy, namespace scope)."
  type        = list(string)
}

variable "vpc_id" {
  description = "VPC of the cluster; the Lambda runs in it to reach the private API endpoint."
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnets for the Lambda (outbound through the NAT gateway)."
  type        = list(string)
}

variable "lambda_package_dir" {
  description = "Folder built by lambda/build.sh (handler + dependencies)."
  type        = string
}

variable "bedrock_region" {
  description = "Region the Lambda calls Amazon Bedrock in."
  type        = string
}

variable "model_id" {
  description = "Bedrock model or inference profile ID for the analysis."
  type        = string
}

variable "fallback_model_id" {
  description = "Bedrock model ID retried when the main model declines a request."
  type        = string
}

variable "sender_email" {
  description = "Verified SES sender, e.g. eks-alerts@tt.cloud."
  type        = string
}

variable "recipient_emails" {
  description = "Team addresses that receive the incident notes."
  type        = list(string)

  validation {
    condition     = length(var.recipient_emails) > 0
    error_message = "Give at least one recipient."
  }
}

variable "create_sender_identity" {
  description = "Create the SES identity for sender_email here (SES then emails a verification link)."
  type        = bool
  default     = true
}

variable "log_tail_lines" {
  description = "Log lines read per container (current and before the last restart)."
  type        = number
  default     = 80
}

variable "max_concurrency" {
  description = "Most Lambda runs at once: caps Bedrock spend during an alert storm."
  type        = number
  default     = 5
}

variable "tags" {
  description = "Tags for every resource in this module."
  type        = map(string)
  default     = {}
}
