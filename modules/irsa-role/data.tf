# =============================================================================
# File   : modules/irsa-role/data.tf
# Purpose: Data sources: read-only lookups (account, Region, IAM policy documents, other stacks' state) used in this folder.
# =============================================================================

# Trust policy: only tokens from this cluster, for exactly these service accounts,
# may assume the role (sub = system:serviceaccount:<namespace>:<name>).
data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.issuer}:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.issuer}:sub"
      values   = [for sa in var.service_accounts : "system:serviceaccount:${sa}"]
    }
  }
}
