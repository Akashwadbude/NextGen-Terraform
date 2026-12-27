# =============================================================================
# File   : modules/incident-assistant/outputs.tf
# Purpose: Outputs of the incident-assistant module.
# =============================================================================

output "topic_arn" {
  description = "SNS topic for pod alerts; passed to modules/monitoring as incident_topic_arn."
  value       = aws_sns_topic.alerts.arn
}

output "function_name" {
  description = "Lambda function name (logs: /aws/lambda/<name>)."
  value       = aws_lambda_function.this.function_name
}

output "lambda_role_arn" {
  description = "IAM role of the Lambda (has a read-only EKS access entry)."
  value       = aws_iam_role.lambda.arn
}
