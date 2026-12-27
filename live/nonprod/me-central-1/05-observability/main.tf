# =============================================================================
# File   : live/nonprod/me-central-1/05-observability/main.tf
# Purpose: Stack 05-observability: Prometheus, Alertmanager and Grafana
#          (modules/monitoring) and the EKS incident assistant (modules/incident-assistant)
#          for the UAE nonprod cluster. Apply after 03-platform.
#
# BEFORE plan/apply: build the Lambda package
#   modules/incident-assistant/lambda/build.sh   (Jenkins: stage "Build Lambda")
# =============================================================================

# Alert -> SNS -> Lambda -> Bedrock -> email. Built first: its topic is an input below.
module "incident_assistant" {
  source = "../../../../modules/incident-assistant"

  name                      = local.name
  environment_label         = var.environment_label
  cluster_name              = local.eks.cluster_name
  cluster_security_group_id = local.eks.cluster_security_group_id
  app_namespaces            = local.eks.app_namespaces
  vpc_id                    = local.network.vpc_id
  private_subnet_ids        = local.network.private_subnet_ids
  lambda_package_dir        = "${path.root}/../../../../modules/incident-assistant/lambda/build"
  bedrock_region            = var.bedrock_region
  model_id                  = var.bedrock_model_id
  fallback_model_id         = var.bedrock_fallback_model_id
  sender_email              = var.alert_sender_email
  recipient_emails          = var.alert_recipient_emails
  tags                      = local.tags
}

# Metrics, dashboards and alert routing. Pod alerts in the app namespaces go to the
# incident assistant's SNS topic.
module "monitoring" {
  source = "../../../../modules/monitoring"

  name               = local.name
  cluster_name       = local.eks.cluster_name
  oidc_provider_arn  = local.eks.oidc_provider_arn
  oidc_issuer_url    = local.eks.oidc_issuer_url
  chart_version      = var.kube_prometheus_stack_version
  app_namespaces     = local.eks.app_namespaces
  incident_topic_arn = module.incident_assistant.topic_arn
  grafana_hostname   = var.grafana_hostname
  certificate_arn    = local.platform.certificate_arn
  tags               = local.tags
}
