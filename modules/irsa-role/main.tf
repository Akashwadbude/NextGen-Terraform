# =============================================================================
# File   : modules/irsa-role/main.tf
# Purpose: IRSA role module (IAM Roles for Service Accounts).
#          Creates an IAM role that only the named Kubernetes service accounts can assume,
#          so pods get AWS permissions without any access keys.
# =============================================================================

# Issuer URL without https://, as IAM condition keys expect it.
locals {
  issuer = replace(var.oidc_issuer_url, "https://", "")
}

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

# The IAM role itself.
resource "aws_iam_role" "this" {
  name               = var.name
  assume_role_policy = data.aws_iam_policy_document.assume.json
  tags               = var.tags
}

# Optional custom permissions written for this role.
resource "aws_iam_role_policy" "inline" {
  count  = var.policy_json == null ? 0 : 1
  name   = "${var.name}-policy"
  role   = aws_iam_role.this.id
  policy = var.policy_json
}

# Optional AWS-managed policies attached to the role.
resource "aws_iam_role_policy_attachment" "managed" {
  for_each   = toset(var.managed_policy_arns)
  role       = aws_iam_role.this.name
  policy_arn = each.value
}
