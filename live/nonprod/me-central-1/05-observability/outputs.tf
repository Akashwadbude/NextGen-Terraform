# =============================================================================
# File   : live/nonprod/me-central-1/05-observability/outputs.tf
# Purpose: Outputs of 05-observability.
# =============================================================================

output "grafana_admin_password_command" {
  description = "Prints the generated Grafana admin password."
  value       = module.monitoring.grafana_admin_password_command
}

output "grafana_port_forward_command" {
  description = "Opens Grafana on http://localhost:3000 without an Ingress."
  value       = "kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80"
}

output "incident_topic_arn" {
  description = "SNS topic Alertmanager publishes pod alerts to."
  value       = module.incident_assistant.topic_arn
}

output "incident_function_name" {
  description = "Incident assistant Lambda (logs in /aws/lambda/<name>)."
  value       = module.incident_assistant.function_name
}
