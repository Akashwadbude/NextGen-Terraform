# =============================================================================
# File   : live/nonprod/me-central-1/03-platform/outputs.tf
# Purpose: Certificate and External Secrets role, needed by the Helm charts in the next step.
# =============================================================================

output "certificate_arn" {
  description = "ACM certificate for ALB Ingresses (alb.ingress.kubernetes.io/certificate-arn)."
  value       = module.acm.certificate_arn
}

output "certificate_validation_records" {
  description = "Add these to DNS if the zone is not in Route 53."
  value       = module.acm.validation_records
}

output "external_secrets_role_arn" {
  description = "IRSA role used by External Secrets."
  value       = module.platform_addons.external_secrets_role_arn
}
