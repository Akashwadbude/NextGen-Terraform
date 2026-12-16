# =============================================================================
# File   : live/global/me-central-1/ecr/main.tf
# Purpose: Stack: global ECR. Creates the 25 image repositories shared by every environment,
#          so one image built per release tag is promoted dev -> QA -> UAT (-> prod later).
# =============================================================================

# One repository per application module, shared by every environment:
# the same image built once is promoted from dev to QA to UAT (and later prod).
variable "repositories" {
  description = "Module names (lowercase), one ECR repository each."
  type        = list(string)
}

variable "pull_account_ids" {
  description = "Other AWS accounts allowed to pull, e.g. a future prod account."
  type        = list(string)
  default     = []
}

# Create the repositories with modules/ecr, named nextgen/<module>.
module "ecr" {
  source = "../../../../modules/ecr"

  repository_prefix = var.company
  repositories      = var.repositories
  pull_account_ids  = var.pull_account_ids
  tags              = local.tags
}

output "repository_urls" {
  description = "Repository URL by module."
  value       = module.ecr.repository_urls
}
