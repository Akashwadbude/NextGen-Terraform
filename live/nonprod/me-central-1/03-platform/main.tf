# =============================================================================
# File   : live/nonprod/me-central-1/03-platform/main.tf
# Purpose: Stack 03-platform: cluster add-ons (ALB controller, autoscaler, External Secrets,
#          metrics-server) and the TLS certificate for *.tt.cloud.
# =============================================================================

# Install the cluster add-ons with modules/platform-addons. External Secrets may read
# only secrets under nextgen/nonprod/.
module "platform_addons" {
  source = "../../../../modules/platform-addons"

  name                         = local.name
  cluster_name                 = local.eks.cluster_name
  vpc_id                       = local.network.vpc_id
  oidc_provider_arn            = local.eks.oidc_provider_arn
  oidc_issuer_url              = local.eks.oidc_issuer_url
  secrets_manager_prefix       = "${var.company}/${var.environment}/"
  chart_versions               = var.chart_versions
  cluster_autoscaler_image_tag = var.cluster_autoscaler_image_tag
  tags                         = local.tags
}

# TLS certificate for the BU hostnames served by the ALBs (e.g. test-uae-be.tt.cloud).
module "acm" {
  source = "../../../../modules/acm"

  domain_name               = var.certificate_domain
  subject_alternative_names = var.certificate_sans
  route53_zone_id           = var.route53_zone_id
  tags                      = local.tags
}
