# =============================================================================
# File   : modules/platform-addons/locals.tf
# Purpose: Local values (names, tags and other computed values) used in this folder.
# =============================================================================

locals {
  region     = data.aws_region.current.region
  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition
}
