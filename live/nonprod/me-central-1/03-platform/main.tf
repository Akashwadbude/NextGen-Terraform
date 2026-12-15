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

# TLS certificate for the BU hostnames served by the ALBs.
module "acm" {
  source = "../../../../modules/acm"

  domain_name               = var.certificate_domain
  subject_alternative_names = var.certificate_sans
  route53_zone_id           = var.route53_zone_id
  tags                      = local.tags
}
