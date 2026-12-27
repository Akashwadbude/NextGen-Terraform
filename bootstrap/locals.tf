# =============================================================================
# File   : bootstrap/locals.tf
# Purpose: Local values (names, tags and other computed values) used in this folder.
# =============================================================================

locals {
  # S3 names are global, so the account ID keeps them unique.
  bucket_name = "${var.company}-tfstate-${data.aws_caller_identity.current.account_id}-${var.region_code}"
}

locals {
  terraform_role_name = "${var.company}-terraform" # nextgen-terraform
  account_id          = data.aws_caller_identity.current.account_id
}
