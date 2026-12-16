# =============================================================================
# File   : modules/ecr/main.tf
# Purpose: ECR module: one private container image repository per application module,
#          with immutable tags, vulnerability scanning and automatic clean-up of old images.
# =============================================================================

# One repository per module, named <prefix>/<module>, e.g. nextgen/com.tetsh.payer.
resource "aws_ecr_repository" "this" {
  for_each = toset(var.repositories)

  name                 = "${var.repository_prefix}/${each.value}"
  image_tag_mutability = "IMMUTABLE" # a release tag can never be overwritten
  force_delete         = false       # refuse to delete a repository that still has images

  image_scanning_configuration {
    scan_on_push = true # vulnerability scan on every push
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = merge(var.tags, { Name = "${var.repository_prefix}/${each.value}", Module = each.value })
}

# Clean-up rules so storage cost stays flat: drop untagged images after N days and
# keep only the newest N tagged release images.
resource "aws_ecr_lifecycle_policy" "this" {
  for_each   = aws_ecr_repository.this
  repository = each.value.name

  policy = jsonencode({
    rules = [
      {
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
        rulePriority = 2
        description  = "Keep the last ${var.max_tagged_images} tagged images"
        selection = {
          tagStatus      = "tagged"
          tagPatternList = ["*"]
          countType      = "imageCountMoreThan"
          countNumber    = var.max_tagged_images
        }
        action = { type = "expire" }
      },
    ]
  })
}

# Optional: let other NextGen accounts (e.g. a future prod account) pull images.
data "aws_iam_policy_document" "cross_account_pull" {
  count = length(var.pull_account_ids) > 0 ? 1 : 0

  statement {
    sid = "CrossAccountPull"
    actions = [
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "ecr:BatchCheckLayerAvailability",
    ]
    principals {
      type        = "AWS"
      identifiers = [for id in var.pull_account_ids : "arn:aws:iam::${id}:root"]
    }
  }
}

# Attach the cross-account pull policy, only when pull_account_ids is set.
resource "aws_ecr_repository_policy" "this" {
  for_each   = length(var.pull_account_ids) > 0 ? aws_ecr_repository.this : {}
  repository = each.value.name
  policy     = data.aws_iam_policy_document.cross_account_pull[0].json
}
