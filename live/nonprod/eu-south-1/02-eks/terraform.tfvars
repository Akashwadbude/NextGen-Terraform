# =============================================================================
# File   : live/nonprod/eu-south-1/02-eks/terraform.tfvars
# Purpose: Values for 02-eks: Kubernetes version, node sizing, cluster access and namespaces.
#          Edit the values marked below before the first apply.
# =============================================================================

environment = "nonprod"
region      = "eu-south-1"
region_code = "eus1"

state_bucket = "nextgen-tfstate-123456789012-eus1" # same as ../backend.hcl

# Role Terraform assumes (output terraform_role_arn of /bootstrap).
terraform_role_arn = "arn:aws:iam::123456789012:role/nextgen-terraform"

# Confirm the newest version in standard support before the first apply:
#   aws eks describe-cluster-versions --region eu-south-1
kubernetes_version = "1.35"

# API endpoint stays private. Add the VPN and Jenkins agent CIDRs here.
endpoint_public_access = false
api_allowed_cidrs      = [] # e.g. ["10.0.0.0/16"]

# Sizing: 3 namespaces x 25 modules = 75 pods; 3 nodes = one per AZ. Planning figures.
# Confirm m6i.2xlarge is offered in eu-south-1 for your account.
node_groups = {
  general = {
    instance_types = ["m6i.2xlarge"] # 8 vCPU, 32 GiB
    capacity_type  = "ON_DEMAND"
    min_size       = 3
    max_size       = 8
    desired_size   = 3
    disk_size_gb   = 100
    max_pods       = 110
    labels         = { workload = "apps" }
  }
}

# Fill in the real IAM role ARNs before applying, for example:
#   "arn:aws:iam::123456789012:role/aws-reserved/sso.amazonaws.com/AWSReservedSSO_DevOpsAdmin_xxxx"
platform_admin_role_arns = []
developer_role_arns      = []
jenkins_agent_role_arns  = []

app_namespaces = [
  "qa-eu",
  "uat-eu", "uat-italy",
]
