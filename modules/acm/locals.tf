# =============================================================================
# File   : modules/acm/locals.tf
# Purpose: Local values (names, tags and other computed values) used in this folder.
# =============================================================================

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
