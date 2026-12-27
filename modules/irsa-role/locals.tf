# =============================================================================
# File   : modules/irsa-role/locals.tf
# Purpose: Local values (names, tags and other computed values) used in this folder.
# =============================================================================

# Issuer URL without https://, as IAM condition keys expect it.
locals {
  issuer = replace(var.oidc_issuer_url, "https://", "")
}
