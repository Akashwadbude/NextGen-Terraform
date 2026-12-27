# =============================================================================
# File   : bootstrap/eus1.tfvars
# Purpose: Bootstrap for eu-south-1 (Milan): the state bucket of live/nonprod/eu-south-1.
#
# Run in its own workspace, so the UAE bootstrap state is untouched:
#   terraform workspace new eus1
#   terraform apply -var-file=eus1.tfvars
# Values here override terraform.tfvars (which is also loaded).
# =============================================================================

region      = "eu-south-1"
region_code = "eus1"

# The nextgen-terraform role is account-wide and was created by the UAE run.
create_terraform_role = false
