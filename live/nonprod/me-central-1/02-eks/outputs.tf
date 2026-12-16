# =============================================================================
# File   : live/nonprod/me-central-1/02-eks/outputs.tf
# Purpose: Cluster outputs read by 03-platform and 04-data, plus the kubectl setup command.
# =============================================================================

output "cluster_name" {
  description = "EKS cluster name."
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "Kubernetes API endpoint."
  value       = module.eks.cluster_endpoint
}

output "cluster_certificate_authority_data" {
  description = "Cluster CA certificate (base64)."
  value       = module.eks.cluster_certificate_authority_data
}

output "cluster_security_group_id" {
  description = "Cluster security group (also on the nodes)."
  value       = module.eks.cluster_security_group_id
}

output "oidc_provider_arn" {
  description = "OIDC provider ARN."
  value       = module.eks.oidc_provider_arn
}

output "oidc_issuer_url" {
  description = "OIDC issuer URL."
  value       = module.eks.oidc_issuer_url
}

output "jenkins_deployer_role_arn" {
  description = "Role Jenkins assumes to push images and deploy."
  value       = try(aws_iam_role.jenkins[0].arn, null)
}

output "kubeconfig_command" {
  description = "Command to configure kubectl."
  value       = "aws eks update-kubeconfig --name ${module.eks.cluster_name} --region ${var.region}"
}

output "app_namespaces" {
  description = "Application namespaces."
  value       = var.app_namespaces
}
