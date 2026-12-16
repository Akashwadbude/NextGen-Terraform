# =============================================================================
# File   : modules/acm/main.tf
# Purpose: ACM module: the TLS certificate the ALBs use to serve HTTPS for the BU hostnames.
# =============================================================================

# Request the public TLS certificate (free, auto-renewed by ACM) using DNS validation.
resource "aws_acm_certificate" "this" {
  domain_name               = var.domain_name
  subject_alternative_names = var.subject_alternative_names
  validation_method         = "DNS"
  key_algorithm             = "RSA_2048"

  tags = merge(var.tags, { Name = var.domain_name })

  lifecycle {
    create_before_destroy = true # new cert is issued before the old one is removed
  }
}

# The DNS records ACM asks for to prove we own the domain.
locals {
  validation_records = {
    for o in aws_acm_certificate.this.domain_validation_options : o.domain_name => {
      name  = o.resource_record_name
      type  = o.resource_record_type
      value = o.resource_record_value
    }
  }
}

# Create the validation records automatically, only when the zone is in Route 53.
resource "aws_route53_record" "validation" {
  for_each = var.route53_zone_id == null ? {} : local.validation_records

  zone_id         = var.route53_zone_id
  name            = each.value.name
  type            = each.value.type
  records         = [each.value.value]
  ttl             = 300
  allow_overwrite = true
}

# Wait until ACM confirms the certificate is issued (only with Route 53).
resource "aws_acm_certificate_validation" "this" {
  count = var.route53_zone_id == null ? 0 : 1

  certificate_arn         = aws_acm_certificate.this.arn
  validation_record_fqdns = [for r in aws_route53_record.validation : r.fqdn]
}
