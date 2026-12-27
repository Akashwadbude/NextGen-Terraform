# =============================================================================
# File   : modules/monitoring/variables.tf
# Purpose: Inputs of the monitoring module (Prometheus, Alertmanager, Grafana).
#          Values come from live/<env>/<region>/05-observability/main.tf.
# =============================================================================

variable "name" {
  description = "Name prefix, e.g. nextgen-nonprod-mec1."
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster name, shown on every alert and in Grafana."
  type        = string
}

variable "oidc_provider_arn" {
  description = "Cluster OIDC provider ARN, for the Alertmanager IRSA role."
  type        = string
}

variable "oidc_issuer_url" {
  description = "Cluster OIDC issuer URL, for the Alertmanager IRSA role."
  type        = string
}

variable "chart_version" {
  description = "Pinned kube-prometheus-stack chart version."
  type        = string
}

variable "app_namespaces" {
  description = "Application namespaces whose pod alerts go to the incident assistant."
  type        = list(string)
}

variable "incident_topic_arn" {
  description = "SNS topic that receives pod alerts for the incident assistant. null = no AI routing."
  type        = string
  default     = null
}

variable "incident_alertnames" {
  description = "Alerts sent to the incident assistant (default kube-prometheus-stack rule names)."
  type        = list(string)
  default = [
    "KubePodCrashLooping",
    "KubePodNotReady",
    "KubeContainerWaiting",
    "KubeDeploymentReplicasMismatch",
    "KubeJobFailed",
  ]
}

variable "prometheus_retention" {
  description = "How long Prometheus keeps metrics."
  type        = string
  default     = "15d"
}

variable "prometheus_storage_gb" {
  description = "Prometheus volume size (gp3)."
  type        = number
  default     = 50
}

variable "grafana_hostname" {
  description = "Hostname for Grafana on an internal ALB, e.g. grafana-nonprod-uae.tt.cloud. null = no Ingress (use kubectl port-forward)."
  type        = string
  default     = null
}

variable "certificate_arn" {
  description = "ACM certificate for the Grafana Ingress (output of 03-platform)."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags for the AWS resources (IAM role)."
  type        = map(string)
  default     = {}
}
