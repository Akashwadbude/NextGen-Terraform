# Remote state for every nonprod stack in eu-south-1 (Milan).
# Replace 123456789012 with the NextGen nonprod AWS account ID
# (the bucket is created by /bootstrap).
bucket       = "nextgen-tfstate-123456789012-eus1"
region       = "eu-south-1"
encrypt      = true
use_lockfile = true

# Read and write state as the nextgen-terraform role (output terraform_role_arn of /bootstrap).
assume_role = {
  role_arn = "arn:aws:iam::123456789012:role/nextgen-terraform"
}
