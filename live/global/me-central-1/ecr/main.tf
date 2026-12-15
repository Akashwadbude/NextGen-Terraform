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
