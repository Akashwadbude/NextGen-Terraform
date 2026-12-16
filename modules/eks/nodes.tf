# =============================================================================
# File   : modules/eks/nodes.tf
# Purpose: EKS module, part 2: the worker nodes.
#          Node IAM role, launch template (disk, IMDSv2, kubelet settings) and the
#          managed node groups that run every application pod.
# =============================================================================

# ---------------------------------------------------------------- node role
# Trust policy: only EC2 instances may assume the node role.
data "aws_iam_policy_document" "node_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

# IAM role every worker node runs with.
resource "aws_iam_role" "node" {
  name               = "${var.name}-role-eks-node"
  assume_role_policy = data.aws_iam_policy_document.node_assume.json
  tags               = var.tags
}

# Node permissions: join the cluster, pull images from ECR, and be reachable by SSM
# Session Manager (no SSH keys). The CNI policy is NOT here: vpc-cni has its own IRSA role.
resource "aws_iam_role_policy_attachment" "node" {
  for_each = toset([
    "AmazonEKSWorkerNodePolicy",
    "AmazonEC2ContainerRegistryPullOnly",
    "AmazonSSMManagedInstanceCore",
  ])
  role       = aws_iam_role.node.name
  policy_arn = "arn:${local.partition}:iam::aws:policy/${each.value}"
}

# ---------------------------------------------------------------- launch templates
# Launch template for each node group: encrypted gp3 root disk, IMDSv2 only, detailed
# monitoring, name tags, and kubelet maxPods raised for prefix delegation.
# AL2023 nodes read kubelet settings from the NodeConfig document in user_data.
resource "aws_launch_template" "node" {
  for_each = var.node_groups

  name                   = "${var.name}-lt-eks-${each.key}"
  update_default_version = true # node groups pick up template changes

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required" # IMDSv2 only (blocks SSRF-style metadata theft)
    http_put_response_hop_limit = 2          # 2 so pods on the node can still reach IMDS
  }

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_size           = each.value.disk_size_gb
      volume_type           = "gp3" # gp3: cheaper and faster than gp2
      encrypted             = true  # encrypted root disk
      delete_on_termination = true
    }
  }

  monitoring {
    enabled = true
  }

  user_data = base64encode(<<-USERDATA
    MIME-Version: 1.0
    Content-Type: multipart/mixed; boundary="BOUNDARY"

    --BOUNDARY
    Content-Type: application/node.eks.aws

    apiVersion: node.eks.aws/v1alpha1
    kind: NodeConfig
    spec:
      kubelet:
        config:
          maxPods: ${each.value.max_pods}

    --BOUNDARY--
  USERDATA
  )

  tag_specifications {
    resource_type = "instance"
    tags          = merge(var.tags, { Name = "${var.name}-eks-${each.key}" })
  }

  tag_specifications {
    resource_type = "volume"
    tags          = merge(var.tags, { Name = "${var.name}-eks-${each.key}" })
  }

  tags = var.tags
}

# ---------------------------------------------------------------- node groups
# Managed node groups: EC2 Auto Scaling groups that EKS creates, patches and drains
# for us. Every application pod runs on these Linux nodes, spread across the 3 AZs.
resource "aws_eks_node_group" "this" {
  for_each = var.node_groups

  cluster_name    = aws_eks_cluster.this.name
  node_group_name = "${var.name}-ng-${each.key}"
  node_role_arn   = aws_iam_role.node.arn
  subnet_ids      = var.subnet_ids
  ami_type        = "AL2023_x86_64_STANDARD" # Amazon Linux 2023, x86_64
  capacity_type   = each.value.capacity_type
  instance_types  = each.value.instance_types
  labels          = merge({ "nextgen.io/node-group" = each.key }, each.value.labels)

  scaling_config {
    min_size     = each.value.min_size
    max_size     = each.value.max_size
    desired_size = each.value.desired_size
  }

  update_config {
    max_unavailable_percentage = 33 # rolling updates replace at most a third of the nodes at a time
  }

  launch_template {
    id      = aws_launch_template.node[each.key].id
    version = aws_launch_template.node[each.key].latest_version
  }

  dynamic "taint" {
    for_each = each.value.taints
    content {
      key    = taint.value.key
      value  = taint.value.value
      effect = taint.value.effect
    }
  }

  tags = merge(var.tags, { Name = "${var.name}-ng-${each.key}" })

  # Cluster Autoscaler owns desired_size after the first apply.
  lifecycle {
    ignore_changes = [scaling_config[0].desired_size]
  }

  depends_on = [
    aws_iam_role_policy_attachment.node,
    aws_eks_addon.before_nodes,
  ]
}
