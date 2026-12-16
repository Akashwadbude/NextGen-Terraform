# =============================================================================
# File   : modules/eks/addons.tf
# Purpose: EKS module, part 3: AWS-managed EKS add-ons.
#          Pod networking (VPC CNI), kube-proxy, CoreDNS, Pod Identity agent and the EBS/EFS
#          storage drivers, each with its own IAM role where it needs AWS access.
# =============================================================================

# ---------------------------------------------------------------- IRSA for add-ons
# IAM role for the VPC CNI (pod networking): lets it attach ENIs and IPs to nodes.
module "irsa_vpc_cni" {
  source = "../irsa-role"

  name                = "${var.name}-irsa-vpc-cni"
  oidc_provider_arn   = aws_iam_openid_connect_provider.this.arn
  oidc_issuer_url     = aws_eks_cluster.this.identity[0].oidc[0].issuer
  service_accounts    = ["kube-system:aws-node"]
  managed_policy_arns = ["arn:${local.partition}:iam::aws:policy/AmazonEKS_CNI_Policy"]
  tags                = var.tags
}

# IAM role for the EBS CSI driver: lets it create and attach EBS volumes for pods.
module "irsa_ebs_csi" {
  source = "../irsa-role"

  name                = "${var.name}-irsa-ebs-csi"
  oidc_provider_arn   = aws_iam_openid_connect_provider.this.arn
  oidc_issuer_url     = aws_eks_cluster.this.identity[0].oidc[0].issuer
  service_accounts    = ["kube-system:ebs-csi-controller-sa"]
  managed_policy_arns = ["arn:${local.partition}:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"]
  tags                = var.tags
}

# IAM role for the EFS CSI driver: lets it create EFS access points for pods.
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
# Which add-ons to install and in what order.
locals {
  # The CNI and kube-proxy must exist before nodes join, or nodes never become Ready.
  addons_before_nodes = {
    vpc-cni = {
      role_arn = module.irsa_vpc_cni.arn
      config = jsonencode({
        env = {
          ENABLE_PREFIX_DELEGATION = "true" # /28 IP prefixes per ENI -> up to 110 pods per node
          WARM_PREFIX_TARGET       = "1"    # keep one spare prefix ready for fast pod start
        }
      })
    }
    kube-proxy = { role_arn = null, config = null }
  }

  # These run as pods, so they need nodes first.
  addons_after_nodes = {
    eks-pod-identity-agent = { role_arn = null, config = null }
    coredns                = { role_arn = null, config = jsonencode({ replicaCount = 2 }) } # two CoreDNS pods for availability
    aws-ebs-csi-driver     = { role_arn = module.irsa_ebs_csi.arn, config = null }
    aws-efs-csi-driver     = { role_arn = module.irsa_efs_csi.arn, config = null }
  }
}

# Add-ons installed BEFORE the nodes: without the CNI and kube-proxy, nodes never become Ready.
resource "aws_eks_addon" "before_nodes" {
  for_each = local.addons_before_nodes

  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = each.key
  addon_version               = lookup(var.addon_versions, each.key, null)
  service_account_role_arn    = each.value.role_arn
  configuration_values        = each.value.config
  resolve_conflicts_on_create = "OVERWRITE" # EKS settings win over manual edits
  resolve_conflicts_on_update = "OVERWRITE"
  tags                        = var.tags
}

# Add-ons that run as normal pods, so they are installed AFTER the node group exists.
resource "aws_eks_addon" "after_nodes" {
  for_each = local.addons_after_nodes

  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = each.key
  addon_version               = lookup(var.addon_versions, each.key, null)
  service_account_role_arn    = each.value.role_arn
  configuration_values        = each.value.config
  resolve_conflicts_on_create = "OVERWRITE" # EKS settings win over manual edits
  resolve_conflicts_on_update = "OVERWRITE"
  tags                        = var.tags

  depends_on = [aws_eks_node_group.this]
}
