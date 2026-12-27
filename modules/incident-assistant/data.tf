# =============================================================================
# File   : modules/incident-assistant/data.tf
# Purpose: Data sources: read-only lookups (account, Region, IAM policy documents, other stacks' state) used in this folder.
# =============================================================================

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

data "aws_partition" "current" {}

data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "lambda" {
  # Endpoint and CA of this one cluster. What it may read inside is set by the access entry.
  statement {
    actions   = ["eks:DescribeCluster"]
    resources = ["arn:${local.partition}:eks:${local.region}:${local.account}:cluster/${var.cluster_name}"]
  }

  # Anthropic models only, directly or through an inference profile (cross-Region
  # profiles route to models in other Regions, hence the * Region).
  statement {
    actions = ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"]
    resources = [
      "arn:${local.partition}:bedrock:*::foundation-model/anthropic.*",
      "arn:${local.partition}:bedrock:*:${local.account}:inference-profile/*",
    ]
  }

  statement {
    actions   = ["ses:SendEmail"]
    resources = ["arn:${local.partition}:ses:${local.region}:${local.account}:identity/*"]
  }
}

data "archive_file" "package" {
  type        = "zip"
  source_dir  = var.lambda_package_dir
  output_path = "${path.root}/.build/${local.function}.zip"
}
