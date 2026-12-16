# =============================================================================
# File   : modules/ecr/outputs.tf
# Purpose: Repository URLs and ARNs, used by Jenkins to push and by Helm to pull.
# =============================================================================

output "repository_urls" {
  description = "Repository URL by module name."
  value       = { for k, r in aws_ecr_repository.this : k => r.repository_url }
}

output "repository_arns" {
  description = "Repository ARN by module name."
  value       = { for k, r in aws_ecr_repository.this : k => r.arn }
}
