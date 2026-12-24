# Remote state for every nonprod stack in me-central-1.
# Replace 123456789012 with the NextGen nonprod AWS account ID
# (the bucket is created by /bootstrap).
bucket       = "nextgen-tfstate-123456789012-mec1"
region       = "me-central-1"
encrypt      = true
use_lockfile = true

# Read and write state as the nextgen-terraform role (output terraform_role_arn of /bootstrap).
assume_role = {
  role_arn = "arn:aws:iam::123456789012:role/nextgen-terraform"
}
