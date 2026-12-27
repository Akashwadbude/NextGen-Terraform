# =============================================================================
# File   : modules/incident-assistant/locals.tf
# Purpose: Local values (names, tags and other computed values) used in this folder.
# =============================================================================

locals {
  account   = data.aws_caller_identity.current.account_id
  region    = data.aws_region.current.region
  partition = data.aws_partition.current.partition
  function  = "${var.name}-incident-assistant"
}
