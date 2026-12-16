# =============================================================================
# File   : modules/acm/variables.tf
# Purpose: Inputs of the acm module: certificate names and the optional Route 53 zone.
# =============================================================================

variable "domain_name" {
  description = "Main name on the certificate, e.g. *.tt.cloud."
  type        = string
}

variable "subject_alternative_names" {
  description = "Extra names on the certificate."
  type        = list(string)
  default     = []
}

variable "route53_zone_id" {
  description = "Route 53 hosted zone that owns the domain. null = the DNS team adds the validation records by hand (see the validation_records output)."
  type        = string
  default     = null
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
