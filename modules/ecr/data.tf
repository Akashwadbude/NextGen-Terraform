# =============================================================================
# File   : modules/ecr/data.tf
# Purpose: Data sources: read-only lookups (account, Region, IAM policy documents, other stacks' state) used in this folder.
# =============================================================================

# Builds the policy JSON. Only exists when account IDs are given.
data "aws_iam_policy_document" "cross_account_pull" {
  count = length(var.pull_account_ids) > 0 ? 1 : 0 # var.pull_account_ids <- stack var.pull_account_ids

  statement {
    sid = "CrossAccountPull"

    # Read-only actions: the other account can pull, but never push or delete.
    actions = [
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "ecr:BatchCheckLayerAvailability",
    ]

    principals {
      type = "AWS"
      # One ARN per account ID, e.g. "999999999999" -> "arn:aws:iam::999999999999:root"
      identifiers = [for id in var.pull_account_ids : "arn:aws:iam::${id}:root"]
    }
  }
}

data "aws_caller_identity" "current" {}
