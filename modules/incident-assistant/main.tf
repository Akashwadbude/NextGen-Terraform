# =============================================================================
# File   : modules/incident-assistant/main.tf
# Purpose: EKS incident assistant: Alertmanager -> SNS -> Lambda -> Bedrock -> SES email.
#
#   aws_sns_topic.alerts                  Alertmanager publishes pod alerts here (modules/monitoring)
#   aws_lambda_function.this              reads pod status, events and logs, asks Bedrock, emails
#   aws_iam_role.lambda                   eks:DescribeCluster, bedrock:InvokeModel, ses:SendEmail
#   aws_eks_access_entry.lambda           Kubernetes read-only access, app namespaces only
#   aws_security_group.lambda             HTTPS out; allowed into the cluster API on 443
#   aws_sesv2_email_identity.sender       the From address (must be verified once)
#
# Code: lambda/src/handler.py and lambda/src/eks.py. Package: lambda/build.sh.
# =============================================================================

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_partition" "current" {}

locals {
  account   = data.aws_caller_identity.current.account_id
  region    = data.aws_region.current.region
  partition = data.aws_partition.current.partition
  function  = "${var.name}-incident-assistant"
}

# -----------------------------------------------------------------------------
# 1. SNS topic between Alertmanager and the Lambda. Encrypted with the AWS managed key.
# -----------------------------------------------------------------------------
resource "aws_sns_topic" "alerts" {
  name              = "${var.name}-pod-alerts"
  kms_master_key_id = "alias/aws/sns"
  tags              = var.tags
}

# -----------------------------------------------------------------------------
# 2. IAM role of the Lambda.
# -----------------------------------------------------------------------------
data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda" {
  name               = local.function
  assume_role_policy = data.aws_iam_policy_document.assume.json
  tags               = var.tags
}

# Logs to CloudWatch and network interfaces in the VPC.
resource "aws_iam_role_policy_attachment" "vpc_access" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:${local.partition}:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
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

resource "aws_iam_role_policy" "lambda" {
  name   = "incident-assistant"
  role   = aws_iam_role.lambda.id
  policy = data.aws_iam_policy_document.lambda.json
}

# -----------------------------------------------------------------------------
# 3. Kubernetes access: read-only (pods, logs, events; not Secrets) in the app namespaces.
# -----------------------------------------------------------------------------
resource "aws_eks_access_entry" "lambda" {
  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.lambda.arn
  type          = "STANDARD"
  tags          = var.tags
}

resource "aws_eks_access_policy_association" "lambda" {
  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.lambda.arn
  policy_arn    = "arn:${local.partition}:eks::aws:cluster-access-policy/AmazonEKSViewPolicy"

  access_scope {
    type       = "namespace"
    namespaces = var.app_namespaces
  }

  depends_on = [aws_eks_access_entry.lambda]
}

# -----------------------------------------------------------------------------
# 4. Network: the cluster API is private, so the Lambda runs in the private subnets.
# -----------------------------------------------------------------------------
resource "aws_security_group" "lambda" {
  name        = "${local.function}-sg"
  description = "Incident assistant Lambda: HTTPS out to the cluster API, Bedrock, SES and STS"
  vpc_id      = var.vpc_id
  tags        = merge(var.tags, { Name = "${local.function}-sg" })
}

resource "aws_vpc_security_group_egress_rule" "https" {
  security_group_id = aws_security_group.lambda.id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
  description       = "HTTPS to AWS APIs and the EKS endpoint"
}

resource "aws_vpc_security_group_ingress_rule" "cluster_api_from_lambda" {
  security_group_id            = var.cluster_security_group_id
  referenced_security_group_id = aws_security_group.lambda.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
  description                  = "Kubernetes API from the incident assistant Lambda"
}

# -----------------------------------------------------------------------------
# 5. The function. Package built by lambda/build.sh into var.lambda_package_dir.
# -----------------------------------------------------------------------------
data "archive_file" "package" {
  type        = "zip"
  source_dir  = var.lambda_package_dir
  output_path = "${path.root}/.build/${local.function}.zip"
}

resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${local.function}"
  retention_in_days = 30
  tags              = var.tags
}

resource "aws_lambda_function" "this" {
  function_name    = local.function
  description      = "Explains EKS pod alerts with Bedrock and emails the team"
  role             = aws_iam_role.lambda.arn
  runtime          = "python3.13"
  architectures    = ["x86_64"] # matches the wheels in build.sh
  handler          = "handler.lambda_handler"
  filename         = data.archive_file.package.output_path
  source_code_hash = data.archive_file.package.output_base64sha256
  timeout          = 120
  memory_size      = 512

  reserved_concurrent_executions = var.max_concurrency

  vpc_config {
    subnet_ids         = var.private_subnet_ids
    security_group_ids = [aws_security_group.lambda.id]
  }

  environment {
    variables = {
      CLUSTER_NAME      = var.cluster_name
      CLUSTER_REGION    = local.region
      ENVIRONMENT_LABEL = var.environment_label
      BEDROCK_REGION    = var.bedrock_region
      MODEL_ID          = var.model_id
      FALLBACK_MODEL_ID = var.fallback_model_id
      SENDER_EMAIL      = var.sender_email
      RECIPIENT_EMAILS  = join(",", var.recipient_emails)
      LOG_TAIL_LINES    = tostring(var.log_tail_lines)
    }
  }

  tags = var.tags

  depends_on = [
    aws_cloudwatch_log_group.lambda,
    aws_iam_role_policy_attachment.vpc_access,
  ]
}

# Retry a failed run once; drop alerts older than an hour (they'd be stale anyway).
resource "aws_lambda_function_event_invoke_config" "this" {
  function_name                = aws_lambda_function.this.function_name
  maximum_retry_attempts       = 1
  maximum_event_age_in_seconds = 3600
}

resource "aws_lambda_permission" "sns" {
  statement_id  = "AllowSnsInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.this.function_name
  principal     = "sns.amazonaws.com"
  source_arn    = aws_sns_topic.alerts.arn
}

resource "aws_sns_topic_subscription" "lambda" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "lambda"
  endpoint  = aws_lambda_function.this.arn
}

# -----------------------------------------------------------------------------
# 6. SES sender. SES emails a verification link to this address on creation; while the
#    account is in the SES sandbox, recipients must be verified identities too.
# -----------------------------------------------------------------------------
resource "aws_sesv2_email_identity" "sender" {
  count          = var.create_sender_identity ? 1 : 0
  email_identity = var.sender_email
  tags           = var.tags
}
