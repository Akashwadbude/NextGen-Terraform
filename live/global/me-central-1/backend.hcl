# =============================================================================
# File   : live/global/me-central-1/backend.hcl
# Purpose: WHERE the state of every stack under live/global/me-central-1/ is stored.
#
# WHO READS THIS FILE?
#   Nobody references it from .tf code. You pass it on the command line:
#     cd live/global/me-central-1/ecr
#     terraform init -backend-config=../backend.hcl
#   Terraform merges these settings into the backend "s3" { key = ... } block
#   in ecr/versions.tf. Together they give the full address of the state file:
#     s3://<bucket below>/global/me-central-1/ecr/terraform.tfstate
#
# WHERE DO THE VALUES COME FROM?
#   bucket : the output "state_bucket_name" printed by /bootstrap after its apply.
#            Replace 123456789012 with the real NextGen AWS account ID.
# =============================================================================

bucket       = "nextgen-tfstate-123456789012-mec1" # created by /bootstrap (aws_s3_bucket.state)
region       = "me-central-1"                      # Region the state bucket lives in
encrypt      = true                                # state is encrypted at rest
use_lockfile = true                                # S3-native lock: a second plan/apply waits instead of corrupting state
