# =============================================================================
# File   : modules/efs/outputs.tf
# Purpose: File system and access point IDs for the EFS CSI StorageClass / PersistentVolumes.
# =============================================================================

output "file_system_id" {
  description = "EFS file system ID, for the EFS CSI StorageClass."
  value       = aws_efs_file_system.this.id
}

output "access_point_ids" {
  description = "Access point ID by name."
  value       = { for k, ap in aws_efs_access_point.this : k => ap.id }
}
