# =============================================================================
# File   : modules/monitoring/data.tf
# Purpose: Data sources: read-only lookups (account, Region, IAM policy documents, other stacks' state) used in this folder.
# =============================================================================

data "aws_region" "current" {}

data "aws_iam_policy_document" "alertmanager" {
  count = local.use_incident ? 1 : 0

  statement {
    actions   = ["sns:Publish"]
    resources = [var.incident_topic_arn]
  }

  statement {
    actions   = ["kms:GenerateDataKey*", "kms:Decrypt"]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["sns.${data.aws_region.current.region}.amazonaws.com"]
    }
  }
}
