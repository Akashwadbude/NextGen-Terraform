# =============================================================================
# File   : modules/efs/main.tf
# Purpose: EFS module: shared, encrypted file storage that pods mount over NFS.
#          Used by com.tetsh.fileservice instead of the local disk it used on the server.
# =============================================================================

# The encrypted EFS file system. Elastic throughput scales with use; files untouched
# for 30 days move to the cheaper Infrequent Access class.
resource "aws_efs_file_system" "this" {
  creation_token   = var.name
  encrypted        = true
  performance_mode = "generalPurpose"
  throughput_mode  = "elastic" # throughput scales with use, pay per use

  lifecycle_policy {
    transition_to_ia = "AFTER_30_DAYS" # cold files move to the cheaper storage class
  }

  tags = merge(var.tags, { Name = var.name })
}

# Daily automatic backups through AWS Backup.
resource "aws_efs_backup_policy" "this" {
  file_system_id = aws_efs_file_system.this.id
  backup_policy {
    status = "ENABLED"
  }
}

# Firewall for the EFS mount targets.
resource "aws_security_group" "this" {
  name        = "${var.name}-sg"
  description = "NFS access to ${var.name}"
  vpc_id      = var.vpc_id
  tags        = merge(var.tags, { Name = "${var.name}-sg" })
}

# Only the listed security groups (the EKS nodes) may mount over NFS (port 2049).
resource "aws_vpc_security_group_ingress_rule" "nfs" {
  count = length(var.allowed_security_group_ids)

  security_group_id            = aws_security_group.this.id
  description                  = "NFS from allowed security group ${count.index + 1}"
  referenced_security_group_id = var.allowed_security_group_ids[count.index]
  from_port                    = 2049
  to_port                      = 2049
  ip_protocol                  = "tcp"
}

# One mount target per AZ, so pods in any AZ can mount the file system locally.
resource "aws_efs_mount_target" "this" {
  count = length(var.subnet_ids)

  file_system_id  = aws_efs_file_system.this.id
  subnet_id       = var.subnet_ids[count.index]
  security_groups = [aws_security_group.this.id]
}

# One access point per namespace: each BU sees only its own folder
# (/fileservice/<namespace>) and writes as a fixed POSIX user.
resource "aws_efs_access_point" "this" {
  for_each = var.access_points

  file_system_id = aws_efs_file_system.this.id

  posix_user {
    uid = each.value.uid
    gid = each.value.gid
  }

  root_directory {
    path = each.value.path
    creation_info {
      owner_uid   = each.value.uid
      owner_gid   = each.value.gid
      permissions = "0750" # owner rwx, group rx, others nothing
    }
  }

  tags = merge(var.tags, { Name = "${var.name}-ap-${each.key}" })
}
