# =============================================================================
# File   : live/global/me-central-1/ecr/terraform.tfvars
# Purpose: Values for the global ECR stack: one repository per application module.
#          Edit the values marked below before the first apply.
# =============================================================================

environment = "global"
region      = "me-central-1"
region_code = "mec1"

# 25 application modules. Names are lowercase; spaces become hyphens.
repositories = [
  # be server (.NET 8)
  "com.tetsh.payer",
  "com.tetsh.fileservice",
  "com.tetsh.product",
  "com.tetsh.notification",
  "com.tetsh.queuing",
  "com.tetsh.policy",
  "com.tetsh.paymentorder",
  "com.tetsh.beneficiary",
  "com.tetsh.pio",
  "com.tetsh.network",
  "com.tetsh.inquiry",
  "com.tetsh.inboundservice",
  "com.iris.pio.tool",
  "com.iris.pio.integration",
  # fe server
  "com.tetsh.claim",
  "com.tetsh.common",
  "com.iris.claim.bff",
  "com.iris.uiam.bff",
  "textanalysisapi", # Python
  "tetshboportal",   # front end
  # care server
  "care",
  "care-hdc",
  "caresettings",
  "care-manager",
  "com.tetsh.ocr", # Python
]
