# =============================================================================
# File   : modules/ecr/main.tf
# Purpose: ECR module. One private container image repository per application
#          module, with immutable tags, vulnerability scanning and automatic
#          clean-up of old images.
#
# EVERY var.* IN THIS FILE comes from modules/ecr/variables.tf, which is filled by
# module "ecr" { ... } in live/global/me-central-1/ecr/main.tf.
#
# WHAT GETS CREATED (with today's values):
#   aws_ecr_repository.this         x 25   (one per name in var.repositories)
#   aws_ecr_lifecycle_policy.this   x 25   (one per repository)
#   aws_ecr_repository_policy.this  x 0    (only when var.pull_account_ids is not empty)
#   aws_ecr_replication_configuration.this x 1 (only when var.replication_regions is not empty)
# =============================================================================

# -----------------------------------------------------------------------------
# 1. The repositories.
#
# for_each = toset(var.repositories)
#   Runs this block once per name in the list. In each run, each.value is the
#   current name, e.g. "com.tetsh.payer".
#   toset() turns the list into a set: for_each needs unique keys.
#   Each repository is tracked by its name, e.g.
#     aws_ecr_repository.this["com.tetsh.payer"]
#   so removing one name from the list removes only that repository.
# -----------------------------------------------------------------------------
resource "aws_ecr_repository" "this" {
  for_each = toset(var.repositories) # var.repositories <- stack var.repositories <- terraform.tfvars

  # var.repository_prefix <- stack var.company = "nextgen"
  # each.value            <- one name from the list
  # Result: "nextgen/com.tetsh.payer"
  name = "${var.repository_prefix}/${each.value}"

  # A pushed tag (e.g. payer:1.4.0) can never be overwritten. What QA tested is
  # byte-for-byte what UAT and prod run.
  image_tag_mutability = "IMMUTABLE"

  # Terraform refuses to delete a repository that still holds images
  # (protects against an accidental destroy).
  force_delete = false

  image_scanning_configuration {
    scan_on_push = true # every pushed image is scanned for known vulnerabilities (CVEs)
  }

  encryption_configuration {
    encryption_type = "AES256" # images encrypted at rest with an AWS-managed key
  }

  # var.tags <- stack local.tags. merge() adds two per-repository tags:
  #   Name   = "nextgen/com.tetsh.payer"
  #   Module = "com.tetsh.payer"
  # (The provider's default_tags are added on top automatically.)
  tags = merge(var.tags, { Name = "${var.repository_prefix}/${each.value}", Module = each.value })
}

# -----------------------------------------------------------------------------
# 2. Clean-up rules, so storage cost stays flat.
#
# for_each = aws_ecr_repository.this
#   Loops over the 25 repositories created above (a map keyed by name).
#   each.value is one whole repository object, so each.value.name is
#   "nextgen/com.tetsh.payer".
#   This reference also makes Terraform create the repositories FIRST.
#
# jsonencode() turns the HCL map below into the JSON text ECR expects.
# -----------------------------------------------------------------------------
resource "aws_ecr_lifecycle_policy" "this" {
  for_each   = aws_ecr_repository.this
  repository = each.value.name # the repository this policy belongs to

  policy = jsonencode({
    rules = [
      {
        # Rule 1: untagged images (leftover layers from rebuilds).
        # var.untagged_expiry_days <- module default 7 (the stack doesn't pass it)
        rulePriority = 1
        description  = "Expire untagged images after ${var.untagged_expiry_days} days"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = var.untagged_expiry_days
        }
        action = { type = "expire" }
      },
      {
        # Rule 2: tagged images. Keep the newest N, expire older ones.
        # var.max_tagged_images <- module default 100 (the stack doesn't pass it)
        rulePriority = 2
        description  = "Keep the last ${var.max_tagged_images} tagged images"
        selection = {
          tagStatus      = "tagged"
          tagPatternList = ["*"] # "*" = any tag
          countType      = "imageCountMoreThan"
          countNumber    = var.max_tagged_images
        }
        action = { type = "expire" }
      },
    ]
  })
}

# -----------------------------------------------------------------------------
# 3. OPTIONAL: let other AWS accounts (e.g. a future prod account) PULL images.
#    Off today, because var.pull_account_ids = [] (stack default).
#
# "Create only if" switches:
#   count    = condition ? 1 : 0     -> 1 copy or none
#   for_each = condition ? map : {}  -> one per item, or none
# -----------------------------------------------------------------------------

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

# Attaches that policy to every repository (or to none when the list is empty).
resource "aws_ecr_repository_policy" "this" {
  for_each   = length(var.pull_account_ids) > 0 ? aws_ecr_repository.this : {}
  repository = each.value.name

  # [0] = the single copy created by count = 1 above
  policy = data.aws_iam_policy_document.cross_account_pull[0].json
}

# -----------------------------------------------------------------------------
# 4. OPTIONAL: copy every image to other Regions (on today: eu-south-1).
#    var.replication_regions <- stack var.replication_regions <- terraform.tfvars
#
# ECR copies each push under "<prefix>/" to the same repository name in each
# destination Region, e.g. nextgen/com.tetsh.payer in eu-south-1, and creates the
# replica repository on first push.
#
# NOTE: this is ONE setting per registry (account + Region). If anything else
# in this account already manages ECR replication, merge the rules there instead.
# Replica repositories don't copy immutable tags or lifecycle rules; add an ECR
# repository creation template in the destination Region for that.
# -----------------------------------------------------------------------------
data "aws_caller_identity" "current" {}

resource "aws_ecr_replication_configuration" "this" {
  count = length(var.replication_regions) > 0 ? 1 : 0

  replication_configuration {
    rule {
      # One destination per Region in the list, in this same account.
      dynamic "destination" {
        for_each = var.replication_regions
        content {
          region      = destination.value
          registry_id = data.aws_caller_identity.current.account_id
        }
      }

      # Only our repositories: names starting with "nextgen/".
      repository_filter {
        filter      = "${var.repository_prefix}/"
        filter_type = "PREFIX_MATCH"
      }
    }
  }
}
