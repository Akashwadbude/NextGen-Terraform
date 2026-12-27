# =============================================================================
# File   : live/nonprod/me-central-1/03-platform/terraform.tfvars
# Purpose: Values for 03-platform: add-on chart versions and the TLS certificate.
#          Edit the values marked below before the first apply.
# =============================================================================

environment = "nonprod"
region      = "me-central-1"
region_code = "mec1"

state_bucket = "nextgen-tfstate-123456789012-mec1"

# Role Terraform assumes (output terraform_role_arn of /bootstrap).
terraform_role_arn = "arn:aws:iam::123456789012:role/nextgen-terraform"

# Latest chart versions at the time of writing. Upgrade deliberately.
chart_versions = {
  aws_load_balancer_controller = "3.8.0"
  cluster_autoscaler           = "9.61.0"
  external_secrets             = "2.15.0"
  metrics_server               = "3.14.0"
}

# Must match the cluster minor version (kubernetes_version in 02-eks).
cluster_autoscaler_image_tag = "v1.35.0"

# Wildcard covers the BU hostnames such as test-uae-be.tt.cloud.
certificate_domain = "*.tt.cloud"
certificate_sans   = []
route53_zone_id    = null # set it if tt.cloud is hosted in Route 53
