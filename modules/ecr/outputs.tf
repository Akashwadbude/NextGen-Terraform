# =============================================================================
# File   : modules/ecr/outputs.tf
# Purpose: What the module hands BACK to the stack that called it.
#
# HOW THE STACK READS THESE:
#   module.<module block name>.<output name>
#   e.g. live/global/me-central-1/ecr/main.tf uses  module.ecr.repository_urls
#
# Both outputs are MAPS built with a "for" expression over the 25 repositories:
#   { for k, r in aws_ecr_repository.this : k => r.<attribute> }
#     k = the for_each key, e.g. "com.tetsh.payer"
#     r = that repository's object, with attributes AWS filled in after creation
# =============================================================================

# Used by the stack's output "repository_urls" -> Jenkins (docker push) and Helm (image.repository).
# e.g. "com.tetsh.payer" = "123456789012.dkr.ecr.me-central-1.amazonaws.com/nextgen/com.tetsh.payer"
output "repository_urls" {
  description = "Repository URL by module name."
  value       = { for k, r in aws_ecr_repository.this : k => r.repository_url }
}

# Not used by the stack today. Available for IAM policies that need exact ARNs, e.g.
# "com.tetsh.payer" = "arn:aws:ecr:me-central-1:123456789012:repository/nextgen/com.tetsh.payer"
output "repository_arns" {
  description = "Repository ARN by module name."
  value       = { for k, r in aws_ecr_repository.this : k => r.arn }
}
