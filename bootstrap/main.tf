# =============================================================================
# File   : bootstrap/main.tf
# Purpose: Creates the S3 bucket that stores Terraform state for every other stack.
#          Run once per AWS account, before any stack under live/.
# =============================================================================

variable "company" {
  description = "Company short name."
  type        = string
  default     = "nextgen"
}

variable "region" {
  description = "AWS Region for the state bucket."
  type        = string
}

variable "region_code" {
  description = "Short Region code used in names."
  type        = string
}

# AWS provider with the standard NextGen tags on everything it creates.
provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Company    = "NextGen"
      ManagedBy  = "terraform"
      Repository = "NextGen-Terraform"
      Purpose    = "terraform-state"
    }
  }
}

# Account ID, used to make the bucket name globally unique.
data "aws_caller_identity" "current" {}

locals {
  # S3 names are global, so the account ID keeps them unique.
  bucket_name = "${var.company}-tfstate-${data.aws_caller_identity.current.account_id}-${var.region_code}"
}

# The state bucket. prevent_destroy stops Terraform from ever deleting it by mistake.
resource "aws_s3_bucket" "state" {
  bucket = local.bucket_name

  lifecycle {
    prevent_destroy = true
  }
}

# Versioning: every state change is kept, so a broken state file can be rolled back.
resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Encrypt state at rest with KMS (state can contain sensitive values).
resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
    bucket_key_enabled = true # fewer KMS calls -> lower cost
  }
}

# Block every form of public access.
resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Disable ACLs: access is controlled only by IAM and the bucket policy.
resource "aws_s3_bucket_ownership_controls" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    object_ownership = "BucketOwnerEnforced" # ACLs disabled
  }
}

# Delete old state versions after 90 days to keep the bucket tidy.
resource "aws_s3_bucket_lifecycle_configuration" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    id     = "expire-old-state-versions"
    status = "Enabled"
    filter {}
    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}

# Bucket policy: refuse any request that is not over HTTPS.
data "aws_iam_policy_document" "tls_only" {
  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.state.arn,
      "${aws_s3_bucket.state.arn}/*",
    ]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

# Attach the HTTPS-only policy to the bucket.
resource "aws_s3_bucket_policy" "state" {
  bucket = aws_s3_bucket.state.id
  policy = data.aws_iam_policy_document.tls_only.json

  depends_on = [aws_s3_bucket_public_access_block.state]
}

# Name to copy into live/*/backend.hcl after the first apply.
output "state_bucket_name" {
  description = "Put this name in live/*/backend.hcl."
  value       = aws_s3_bucket.state.bucket
}
