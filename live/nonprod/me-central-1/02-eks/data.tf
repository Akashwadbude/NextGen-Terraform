# =============================================================================
# File   : live/nonprod/me-central-1/02-eks/data.tf
# Purpose: Reads the account ID and the 01-network outputs (VPC and subnet IDs).
# =============================================================================

# Current AWS account ID, used in IAM ARNs.
data "aws_caller_identity" "current" {}

# Outputs of 01-network (VPC and subnet IDs), read from the S3 state bucket.
data "terraform_remote_state" "network" {
  backend = "s3"
  # assume_role: read the other stack's state as the nextgen-terraform role (when set).
  config = merge(
    {
      bucket = var.state_bucket
      key    = "nonprod/me-central-1/01-network/terraform.tfstate"
      region = var.region
    },
    var.terraform_role_arn == null ? {} : { assume_role = { role_arn = var.terraform_role_arn } },
  )
}

# Trust policy: only the Jenkins agent roles listed in tfvars may assume the deployer role.
data "aws_iam_policy_document" "jenkins_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "AWS"
      identifiers = var.jenkins_agent_role_arns
    }
  }
}

# Deployer permissions: log in to ECR, push/pull only nextgen/* images, and look up
# the cluster endpoint. What it may do INSIDE the cluster is set by the access entry in main.tf.
data "aws_iam_policy_document" "jenkins" {
  statement {
    sid       = "EcrLogin"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "EcrPushPull"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:DescribeImages",
      "ecr:DescribeRepositories",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
    ]
    resources = ["arn:aws:ecr:${var.region}:${data.aws_caller_identity.current.account_id}:repository/${var.company}/*"]
  }

  statement {
    sid       = "DescribeCluster"
    actions   = ["eks:DescribeCluster"]
    resources = [module.eks.cluster_arn]
  }
}
