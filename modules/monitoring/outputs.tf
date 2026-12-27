# =============================================================================
# File   : modules/monitoring/outputs.tf
# Purpose: Outputs of the monitoring module.
# =============================================================================

output "namespace" {
  description = "Namespace of Prometheus, Alertmanager and Grafana."
  value       = local.namespace
}

output "grafana_admin_password_command" {
  description = "Command that prints the generated Grafana admin password."
  value       = "kubectl -n ${local.namespace} get secret kube-prometheus-stack-grafana -o jsonpath='{.data.admin-password}' | base64 -d"
}

output "alertmanager_role_arn" {
  description = "IRSA role Alertmanager uses to publish to SNS (null when no incident topic)."
  value       = local.use_incident ? module.irsa_alertmanager[0].arn : null
}
