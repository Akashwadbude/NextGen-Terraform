# =============================================================================
# File   : live/nonprod/eu-south-1/04-data/terraform.tfvars
# Purpose: Values for 04-data: database engine and one RDS instance size per environment.
#          Edit the values marked below before the first apply.
# =============================================================================

environment = "nonprod"
region      = "eu-south-1"
region_code = "eus1"

state_bucket = "nextgen-tfstate-123456789012-eus1"

# Role Terraform assumes (output terraform_role_arn of /bootstrap).
terraform_role_arn = "arn:aws:iam::123456789012:role/nextgen-terraform"

# ASSUMPTION: PostgreSQL. Replace with the engine the application uses today,
# e.g. db_engine = "sqlserver-se", db_engine_version = "16.00", db_port = 1433,
# db_license_model = "license-included".
db_engine         = "postgres"
db_engine_version = "17"
db_port           = 5432

databases = {
  # No dev here: dev runs only in the UAE cluster.
  qa = {
    instance_class = "db.t4g.large"
  }
  uat = {
    instance_class           = "db.m7g.large"
    allocated_storage_gb     = 100
    max_allocated_storage_gb = 500
  }
}
