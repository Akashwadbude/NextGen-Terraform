# =============================================================================
# File   : live/nonprod/eu-south-1/04-data/main.tf
# Purpose: Stack 04-data: databases (one RDS per environment) and EFS file storage.
# =============================================================================

# ---------------------------------------------------------------- RDS: one instance per environment
# One RDS instance per environment (qa, uat; dev is only in the UAE cluster), in the isolated database subnets.
# Only the EKS cluster security group can connect. Each BU gets its own database or
# schema inside its environment's instance, created by the app's migration job.
module "rds" {
  source   = "../../../../modules/rds"
  for_each = var.databases

  identifier                 = "${local.name}-rds-${each.key}"
  engine                     = var.db_engine
  engine_version             = var.db_engine_version
  license_model              = var.db_license_model
  port                       = var.db_port
  instance_class             = each.value.instance_class
  allocated_storage_gb       = each.value.allocated_storage_gb
  max_allocated_storage_gb   = each.value.max_allocated_storage_gb
  multi_az                   = each.value.multi_az
  backup_retention_days      = each.value.backup_retention_days
  deletion_protection        = true
  skip_final_snapshot        = false
  vpc_id                     = local.network.vpc_id
  subnet_ids                 = local.network.database_subnet_ids
  allowed_security_group_ids = [local.eks.cluster_security_group_id]
  tags                       = merge(local.tags, { Tier = each.key })
}

# ---------------------------------------------------------------- EFS for fileservice
# EFS for com.tetsh.fileservice, with one access point (folder) per namespace.
module "efs" {
  source = "../../../../modules/efs"

  name                       = "${local.name}-efs"
  vpc_id                     = local.network.vpc_id
  subnet_ids                 = local.network.database_subnet_ids
  allowed_security_group_ids = [local.eks.cluster_security_group_id]
  access_points = {
    for ns in local.eks.app_namespaces : ns => { path = "/fileservice/${ns}" }
  }
  tags = local.tags
}
