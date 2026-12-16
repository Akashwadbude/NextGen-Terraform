# =============================================================================
# File   : modules/acm/outputs.tf
# Purpose: Certificate ARN and the DNS records that prove domain ownership.
# =============================================================================

output "certificate_arn" {
  description = "Certificate ARN, for the ALB Ingress annotation alb.ingress.kubernetes.io/certificate-arn."
  value       = aws_acm_certificate.this.arn
}

output "validation_records" {
  description = "DNS records that prove domain ownership. Add them by hand when the zone is not in Route 53."
  value       = local.validation_records
}
