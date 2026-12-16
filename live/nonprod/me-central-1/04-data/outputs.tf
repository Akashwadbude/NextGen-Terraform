# =============================================================================
# File   : live/nonprod/me-central-1/04-data/outputs.tf
# Purpose: Database endpoints, password secret ARNs and EFS IDs for the application config.
# =============================================================================

output "rds_endpoints" {
  description = "Database host per environment."
  value       = { for k, m in module.rds : k => m.endpoint }
}

output "rds_master_secret_arns" {
  description = "Secrets Manager secret with each master password."
  value       = { for k, m in module.rds : k => m.master_user_secret_arn }
}

output "efs_file_system_id" {
  description = "EFS ID for the EFS CSI StorageClass."
  value       = module.efs.file_system_id
}

output "efs_access_point_ids" {
  description = "EFS access point per namespace."
  value       = module.efs.access_point_ids
}
