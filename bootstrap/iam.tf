# =============================================================================
# File   : bootstrap/iam.tf
# Purpose: The IAM role that Terraform runs as for every stack under live/.
#
# WHO USES IT:
#   Jenkins agents (and admins on a laptop via SSO) start with their own identity,
#   then ASSUME this role. Every stack does that through:
#     - providers.tf       provider "aws" { assume_role { role_arn = var.terraform_role_arn } }
#     - ../backend.hcl     assume_role = { role_arn = ... }   (to read/write state)
#     - data.tf            terraform_remote_state ... assume_role (to read other stacks' state)
#   No access keys are stored anywhere: STS hands out temporary credentials.
#
# ONE PER ACCOUNT: IAM is global, so create it once per AWS account. When you run
# bootstrap again for a second Region in the same account, set
# create_terraform_role = false in terraform.tfvars.
# =============================================================================

# Who may assume the role: the Jenkins agent role(s) and the admins' SSO role.
# Value: terraform.tfvars.
variable "terraform_runner_arns" {
  description = "IAM principals allowed to assume the Terraform role, e.g. the Jenkins agent role and the DevOps SSO role."
  type        = list(string)

  validation {
    condition     = length(var.terraform_runner_arns) > 0
    error_message = "Add at least one principal (e.g. the Jenkins agent role), or nobody can run Terraform."
  }
}

# false for the second Region of the same account (the role already exists).
variable "create_terraform_role" {
  description = "Create the account-wide Terraform role. Set false when bootstrapping another Region of the same account."
  type        = bool
  default     = true
}

locals {
  terraform_role_name = "${var.company}-terraform" # nextgen-terraform
  account_id          = data.aws_caller_identity.current.account_id
}

# Trust policy: only the listed principals may assume the role.
data "aws_iam_policy_document" "terraform_assume" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]
    principals {
      type        = "AWS"
      identifiers = var.terraform_runner_arns
    }
  }
}

# The role itself. 2-hour sessions: creating EKS and RDS can take 20+ minutes each.
resource "aws_iam_role" "terraform" {
  count = var.create_terraform_role ? 1 : 0

  name                 = local.terraform_role_name
  description          = "Assumed by Jenkins and admins to run Terraform for NextGen infrastructure."
  assume_role_policy   = data.aws_iam_policy_document.terraform_assume.json
  max_session_duration = 7200
}

# Everything except IAM, Organizations and account settings: VPC, EKS, ECR, RDS,
# EFS, ACM, KMS, CloudWatch, S3 (including the state bucket) and so on.
resource "aws_iam_role_policy_attachment" "terraform_power_user" {
  count = var.create_terraform_role ? 1 : 0

  role       = aws_iam_role.terraform[0].name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

# The IAM part, kept narrow: the stacks only create roles and policies named
# nextgen-* (cluster, node, flow-log, IRSA and Jenkins roles) and the EKS OIDC provider.
# Hardening for prod: also require a permissions boundary on the roles it creates,
# so this role can't create a role with more rights than it has.
data "aws_iam_policy_document" "terraform_iam" {
  statement {
    sid       = "ReadIam"
    actions   = ["iam:Get*", "iam:List*"]
    resources = ["*"]
  }

  statement {
    sid = "ManageNextgenRolesAndPolicies"
    actions = [
      "iam:CreateRole", "iam:DeleteRole", "iam:UpdateRole", "iam:UpdateAssumeRolePolicy",
      "iam:TagRole", "iam:UntagRole", "iam:PassRole",
      "iam:PutRolePolicy", "iam:DeleteRolePolicy",
      "iam:AttachRolePolicy", "iam:DetachRolePolicy",
      "iam:CreatePolicy", "iam:DeletePolicy", "iam:CreatePolicyVersion", "iam:DeletePolicyVersion",
      "iam:TagPolicy", "iam:UntagPolicy",
    ]
    resources = [
      "arn:aws:iam::${local.account_id}:role/${var.company}-*",
      "arn:aws:iam::${local.account_id}:policy/${var.company}-*",
    ]
  }

  statement {
    sid = "ManageEksOidcProvider"
    actions = [
      "iam:CreateOpenIDConnectProvider", "iam:DeleteOpenIDConnectProvider",
      "iam:UpdateOpenIDConnectProviderThumbprint",
      "iam:TagOpenIDConnectProvider", "iam:UntagOpenIDConnectProvider",
      "iam:AddClientIDToOpenIDConnectProvider", "iam:RemoveClientIDFromOpenIDConnectProvider",
    ]
    resources = ["arn:aws:iam::${local.account_id}:oidc-provider/*"]
  }

  # EKS, RDS, ELB and Auto Scaling create their AWS service-linked roles on first use.
  statement {
    sid       = "ServiceLinkedRoles"
    actions   = ["iam:CreateServiceLinkedRole"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "terraform_iam" {
  count = var.create_terraform_role ? 1 : 0

  name   = "manage-nextgen-iam"
  role   = aws_iam_role.terraform[0].id
  policy = data.aws_iam_policy_document.terraform_iam.json
}

# Put this ARN in every stack's terraform.tfvars (terraform_role_arn) and in
# live/*/backend.hcl (assume_role).
output "terraform_role_arn" {
  description = "Role every stack assumes. Copy into terraform_role_arn and backend.hcl."
  value       = "arn:aws:iam::${local.account_id}:role/${local.terraform_role_name}"
}
