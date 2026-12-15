# ---------------------------------------------------------------- IRSA for add-ons
module "irsa_vpc_cni" {
  source = "../irsa-role"

  name                = "${var.name}-irsa-vpc-cni"
  oidc_provider_arn   = aws_iam_openid_connect_provider.this.arn
  oidc_issuer_url     = aws_eks_cluster.this.identity[0].oidc[0].issuer
  service_accounts    = ["kube-system:aws-node"]
  managed_policy_arns = ["arn:${local.partition}:iam::aws:policy/AmazonEKS_CNI_Policy"]
  tags                = var.tags
}

module "irsa_ebs_csi" {
  source = "../irsa-role"

  name                = "${var.name}-irsa-ebs-csi"
  oidc_provider_arn   = aws_iam_openid_connect_provider.this.arn
  oidc_issuer_url     = aws_eks_cluster.this.identity[0].oidc[0].issuer
  service_accounts    = ["kube-system:ebs-csi-controller-sa"]
  managed_policy_arns = ["arn:${local.partition}:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"]
  tags                = var.tags
}

module "irsa_efs_csi" {
  source = "../irsa-role"

  name                = "${var.name}-irsa-efs-csi"
  oidc_provider_arn   = aws_iam_openid_connect_provider.this.arn
  oidc_issuer_url     = aws_eks_cluster.this.identity[0].oidc[0].issuer
  service_accounts    = ["kube-system:efs-csi-controller-sa", "kube-system:efs-csi-node-sa"]
  managed_policy_arns = ["arn:${local.partition}:iam::aws:policy/service-role/AmazonEFSCSIDriverPolicy"]
  tags                = var.tags
}

# ---------------------------------------------------------------- add-ons
locals {
  # The CNI and kube-proxy must exist before nodes join, or nodes never become Ready.
  addons_before_nodes = {
    vpc-cni = {
      role_arn = module.irsa_vpc_cni.arn
      config = jsonencode({
        env = {
          ENABLE_PREFIX_DELEGATION = "true"
          WARM_PREFIX_TARGET       = "1"
        }
      })
    }
    kube-proxy = { role_arn = null, config = null }
  }

  # These run as pods, so they need nodes first.
  addons_after_nodes = {
    eks-pod-identity-agent = { role_arn = null, config = null }
    coredns                = { role_arn = null, config = jsonencode({ replicaCount = 2 }) }
    aws-ebs-csi-driver     = { role_arn = module.irsa_ebs_csi.arn, config = null }
    aws-efs-csi-driver     = { role_arn = module.irsa_efs_csi.arn, config = null }
  }
}

resource "aws_eks_addon" "before_nodes" {
  for_each = local.addons_before_nodes

  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = each.key
  addon_version               = lookup(var.addon_versions, each.key, null)
  service_account_role_arn    = each.value.role_arn
  configuration_values        = each.value.config
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"
  tags                        = var.tags
}

resource "aws_eks_addon" "after_nodes" {
  for_each = local.addons_after_nodes

  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = each.key
  addon_version               = lookup(var.addon_versions, each.key, null)
  service_account_role_arn    = each.value.role_arn
  configuration_values        = each.value.config
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"
  tags                        = var.tags

  depends_on = [aws_eks_node_group.this]
}
