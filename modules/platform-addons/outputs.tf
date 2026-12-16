# =============================================================================
# File   : modules/platform-addons/outputs.tf
# Purpose: IRSA role ARNs of the platform add-ons.
# =============================================================================

output "lb_controller_role_arn" {
  description = "IRSA role of the AWS Load Balancer Controller."
  value       = module.irsa_lb_controller.arn
}

output "cluster_autoscaler_role_arn" {
  description = "IRSA role of Cluster Autoscaler."
  value       = module.irsa_cluster_autoscaler.arn
}

output "external_secrets_role_arn" {
  description = "IRSA role of External Secrets Operator."
  value       = module.irsa_external_secrets.arn
}
