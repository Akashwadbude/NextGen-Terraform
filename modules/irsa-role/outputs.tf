# =============================================================================
# File   : modules/irsa-role/outputs.tf
# Purpose: Role ARN to put in the service account annotation eks.amazonaws.com/role-arn.
# =============================================================================

output "arn" {
  description = "Role ARN, for the eks.amazonaws.com/role-arn service account annotation."
  value       = aws_iam_role.this.arn
}

output "name" {
  description = "Role name."
  value       = aws_iam_role.this.name
}
