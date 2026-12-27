# =============================================================================
# File   : modules/vpc/data.tf
# Purpose: Data sources: read-only lookups (account, Region, IAM policy documents, other stacks' state) used in this folder.
# =============================================================================

# Current Region, used to build the VPC endpoint service names.
data "aws_region" "current" {}

# Trust policy: only the VPC Flow Logs service may use the flow-log role.
data "aws_iam_policy_document" "flow_logs_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

# Permissions: write flow logs into the flow-log group (main.tf) and nothing else.
data "aws_iam_policy_document" "flow_logs" {
  statement {
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams",
    ]
    resources = var.enable_flow_logs ? ["${aws_cloudwatch_log_group.flow_logs[0].arn}:*"] : ["*"]
  }
}
