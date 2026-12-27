# =============================================================================
# File   : live/global/me-central-1/ecr/main.tf
# Purpose: Stack "global ECR". Creates the 25 image repositories shared by every
#          environment, so one image built per release tag is promoted
#          dev -> QA -> UAT (-> pre-prod -> prod later).
#
# FLOW OF VALUES IN THIS STACK
#
#   terraform.tfvars                this file                         modules/ecr
#   ----------------                ---------                         -----------
#   repositories = [...]     ->  var.repositories        ->  repositories       = ...
#   (default "nextgen")      ->  var.company             ->  repository_prefix  = ...
#   (default [])             ->  var.pull_account_ids    ->  pull_account_ids   = ...
#   ["eu-south-1"]           ->  var.replication_regions ->  replication_regions = ...
#   environment, project...  ->  local.tags              ->  tags               = ...
#                                                            untagged_expiry_days = 7   (module default)
#                                                            max_tagged_images    = 100 (module default)
#
#   modules/ecr/outputs.tf  repository_urls  ->  module.ecr.repository_urls  ->  output below
# =============================================================================

# -----------------------------------------------------------------------------
# Inputs specific to this stack (the common ones are in variables-common.tf).
# -----------------------------------------------------------------------------

# Value: the list of 25 names in terraform.tfvars.
# Sent to: module "ecr" below -> modules/ecr variable "repositories".
variable "repositories" {
  description = "Module names (lowercase), one ECR repository each."
  type        = list(string)
}

# Value: not set in terraform.tfvars, so the default [] applies (feature off).
# Sent to: module "ecr" below -> modules/ecr variable "pull_account_ids".
variable "pull_account_ids" {
  description = "Other AWS accounts allowed to pull, e.g. a future prod account."
  type        = list(string)
  default     = []
}

# Value: ["eu-south-1"] in terraform.tfvars.
# Sent to: module "ecr" below -> modules/ecr variable "replication_regions".
variable "replication_regions" {
  description = "Regions that get a copy of every nextgen/* image, e.g. eu-south-1 for the Italy clusters."
  type        = list(string)
  default     = []
}

# -----------------------------------------------------------------------------
# Call the module.
#   LEFT of "="  : an input slot declared in modules/ecr/variables.tf
#   RIGHT of "=" : a value from THIS stack (var.* or local.*)
# The module never reads tfvars itself; it only gets what is passed here.
# -----------------------------------------------------------------------------
module "ecr" {
  # Folder holding the module code. "terraform init" copies it into
  # .terraform/modules/ecr. Path is relative to this folder (4 levels up to the repo root).
  source = "../../../../modules/ecr"

  # var.company = "nextgen" (default in variables-common.tf)
  # -> modules/ecr var.repository_prefix -> repository names "nextgen/<module>"
  repository_prefix = var.company

  # var.repositories = the 25 names from terraform.tfvars
  # -> modules/ecr var.repositories -> for_each creates one repository per name
  repositories = var.repositories

  # var.pull_account_ids = [] (default) -> no cross-account pull policy is created
  pull_account_ids = var.pull_account_ids

  # var.replication_regions = ["eu-south-1"] (terraform.tfvars)
  # -> modules/ecr copies every image to Milan for the EU nonprod cluster
  replication_regions = var.replication_regions

  # local.tags from variables-common.tf -> added to each repository's own tags
  tags = local.tags

  # Not passed, so the module defaults apply (see modules/ecr/variables.tf):
  #   untagged_expiry_days = 7    delete untagged images after 7 days
  #   max_tagged_images    = 100  keep only the newest 100 tagged images
  # To override, add e.g.  max_tagged_images = 200  here.
}

# -----------------------------------------------------------------------------
# Output.
#   module.ecr.repository_urls = output "repository_urls" in modules/ecr/outputs.tf
#   (pattern: module.<name of the module block>.<name of its output>)
#
# Printed after apply (or with "terraform output"), e.g.
#   "com.tetsh.payer" = "123456789012.dkr.ecr.me-central-1.amazonaws.com/nextgen/com.tetsh.payer"
# Used by Jenkins (docker push <url>:<tag>) and Helm values (image.repository).
# -----------------------------------------------------------------------------
output "repository_urls" {
  description = "Repository URL by module."
  value       = module.ecr.repository_urls
}
