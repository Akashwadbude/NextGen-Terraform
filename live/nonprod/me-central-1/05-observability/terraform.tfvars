# =============================================================================
# File   : live/nonprod/me-central-1/05-observability/terraform.tfvars
# Purpose: Values for 05-observability: chart version, Grafana host, Bedrock model
#          and the incident email addresses. Edit the values marked below.
# =============================================================================

environment = "nonprod"
region      = "me-central-1"
region_code = "mec1"

state_bucket = "nextgen-tfstate-123456789012-mec1"

# Role Terraform assumes (output terraform_role_arn of /bootstrap).
terraform_role_arn = "arn:aws:iam::123456789012:role/nextgen-terraform"

# Latest at the time of writing. Upgrade deliberately (helm search repo ... --versions).
kube_prometheus_stack_version = "96.11.0"

# Internal ALB for Grafana; point this name at it in DNS. null = port-forward only.
grafana_hostname = "grafana-nonprod-uae.tt.cloud"

environment_label = "nonprod-uae"

# ---- Incident assistant (Amazon Bedrock) -----------------------------------------
# UAE: confirm the model below can be called from me-central-1 in your account
# (Bedrock console, Model access / Cross-Region inference). If not, use a nearby
# Region and check with the security team that UAE log extracts may be sent there.
# Claude Opus 5.6 needs the account's data retention set to 30 days (not zero retention).
# Confirm both IDs in the Bedrock console, and enable model access for the account.
bedrock_region            = "me-central-1"
bedrock_model_id          = "global.anthropic.claude-opus-5-6"
bedrock_fallback_model_id = "global.anthropic.claude-opus-4-8"

# EDIT: sender is verified by SES on first apply (it emails a link). While SES is in
# sandbox mode, every recipient must be verified too.
alert_sender_email     = "eks-alerts@tt.cloud"
alert_recipient_emails = ["devops-team@tt.cloud"]
