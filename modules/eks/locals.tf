# =============================================================================
# File   : modules/eks/locals.tf
# Purpose: Local values (names, tags and other computed values) used in this folder.
# =============================================================================

# The cluster is always named <prefix>-eks, e.g. nextgen-nonprod-mec1-eks.
locals {
  cluster_name = "${var.name}-eks"
  partition    = data.aws_partition.current.partition
}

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
