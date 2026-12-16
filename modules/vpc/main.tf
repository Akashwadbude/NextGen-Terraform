# =============================================================================
# File   : modules/vpc/main.tf
# Purpose: VPC module: the private network the EKS cluster, RDS and EFS live in.
#          Builds the VPC, public/private/database subnets in each AZ, internet and NAT
#          gateways, route tables, flow logs and private VPC endpoints for AWS services.
# =============================================================================

# Current Region, used to build the VPC endpoint service names.
data "aws_region" "current" {}

# How many AZs we use, and 1 NAT gateway (cheap) or one per AZ (highly available).
locals {
  az_count  = length(var.azs)
  nat_count = var.single_nat_gateway ? 1 : local.az_count
}

# The VPC itself. DNS hostnames must be on for EKS and private endpoints.
resource "aws_vpc" "this" {
  cidr_block           = var.cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true # required by EKS and private endpoints

  tags = merge(var.tags, { Name = "${var.name}-vpc" })
}

# Internet gateway: lets the public subnets (ALBs, NAT) reach the internet.
resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = merge(var.tags, { Name = "${var.name}-igw" })
}

# ---------------------------------------------------------------- subnets
# Public subnets, one per AZ. Only internet-facing ALBs and the NAT gateway live here.
# The kubernetes.io/role/elb tag tells the ALB controller to use them for public ALBs.
resource "aws_subnet" "public" {
  count = local.az_count

  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.public_subnet_cidrs[count.index]
  availability_zone       = var.azs[count.index]
  map_public_ip_on_launch = false # nothing gets a public IP by accident

  tags = merge(var.tags, {
    Name                                        = "${var.name}-snet-public-${substr(var.azs[count.index], -2, 2)}"
    Tier                                        = "public"
    "kubernetes.io/role/elb"                    = "1"
    "kubernetes.io/cluster/${var.cluster_name}" = "shared"
  })
}

# Private subnets, one per AZ, for EKS nodes and pods (no public IPs).
# The internal-elb tag lets the ALB controller place internal load balancers here.
resource "aws_subnet" "private" {
  count = local.az_count

  vpc_id            = aws_vpc.this.id
  cidr_block        = var.private_subnet_cidrs[count.index]
  availability_zone = var.azs[count.index]

  tags = merge(var.tags, {
    Name                                        = "${var.name}-snet-private-${substr(var.azs[count.index], -2, 2)}"
    Tier                                        = "private"
    "kubernetes.io/role/internal-elb"           = "1"
    "kubernetes.io/cluster/${var.cluster_name}" = "shared"
  })
}

# Database subnets, one per AZ, for RDS and EFS. They get no internet route at all.
resource "aws_subnet" "database" {
  count = local.az_count

  vpc_id            = aws_vpc.this.id
  cidr_block        = var.database_subnet_cidrs[count.index]
  availability_zone = var.azs[count.index]

  tags = merge(var.tags, {
    Name = "${var.name}-snet-db-${substr(var.azs[count.index], -2, 2)}"
    Tier = "database"
  })
}

# ---------------------------------------------------------------- NAT
# Static public IP for each NAT gateway (the address partners see for outbound calls).
resource "aws_eip" "nat" {
  count  = local.nat_count
  domain = "vpc"
  tags   = merge(var.tags, { Name = "${var.name}-eip-nat-${count.index + 1}" })
}

# NAT gateway: outbound-only internet access for the private subnets
# (pulling public images, calling external APIs).
resource "aws_nat_gateway" "this" {
  count = local.nat_count

  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id
  tags          = merge(var.tags, { Name = "${var.name}-nat-${count.index + 1}" })

  depends_on = [aws_internet_gateway.this]
}

# ---------------------------------------------------------------- routing
# Route table for the public subnets.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id
  tags   = merge(var.tags, { Name = "${var.name}-rt-public" })
}

# Public subnets send all internet traffic straight to the internet gateway.
resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

# Attach every public subnet to the public route table.
resource "aws_route_table_association" "public" {
  count          = local.az_count
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# One route table per private subnet, so each AZ can use its own NAT gateway.
resource "aws_route_table" "private" {
  count  = local.az_count
  vpc_id = aws_vpc.this.id
  tags   = merge(var.tags, { Name = "${var.name}-rt-private-${substr(var.azs[count.index], -2, 2)}" })
}

# Private subnets reach the internet only through the NAT gateway.
resource "aws_route" "private_nat" {
  count = local.az_count

  route_table_id         = aws_route_table.private[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[var.single_nat_gateway ? 0 : count.index].id # shared NAT (index 0) or the NAT in the same AZ
}

# Attach each private subnet to its route table.
resource "aws_route_table_association" "private" {
  count          = local.az_count
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[count.index].id
}

# Database subnets get their own route table with no internet route: databases stay isolated.
resource "aws_route_table" "database" {
  vpc_id = aws_vpc.this.id
  tags   = merge(var.tags, { Name = "${var.name}-rt-db" })
}

# Attach every database subnet to the isolated route table.
resource "aws_route_table_association" "database" {
  count          = local.az_count
  subnet_id      = aws_subnet.database[count.index].id
  route_table_id = aws_route_table.database.id
}

# Take over the VPC's default security group and leave it with no rules,
# so nothing can accidentally use an open default.
resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id
  tags   = merge(var.tags, { Name = "${var.name}-sg-default-unused" })
}

# ---------------------------------------------------------------- flow logs
# CloudWatch log group that stores VPC flow logs (who talked to whom), for security and debugging.
resource "aws_cloudwatch_log_group" "flow_logs" {
  count             = var.enable_flow_logs ? 1 : 0
  name              = "/aws/vpc/${var.name}-vpc/flow-logs"
  retention_in_days = var.flow_log_retention_days
  tags              = var.tags
}

# Trust policy: only the VPC Flow Logs service may use the flow-log role.
data "aws_iam_policy_document" "flow_logs_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

# Permissions: write flow logs into the log group above and nothing else.
data "aws_iam_policy_document" "flow_logs" {
  statement {
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams",
    ]
    resources = var.enable_flow_logs ? ["${aws_cloudwatch_log_group.flow_logs[0].arn}:*"] : ["*"]
  }
}

# IAM role the Flow Logs service assumes to write to CloudWatch.
resource "aws_iam_role" "flow_logs" {
  count              = var.enable_flow_logs ? 1 : 0
  name               = "${var.name}-role-vpc-flow-logs"
  assume_role_policy = data.aws_iam_policy_document.flow_logs_assume.json
  tags               = var.tags
}

# Attach the write permissions to the flow-log role.
resource "aws_iam_role_policy" "flow_logs" {
  count  = var.enable_flow_logs ? 1 : 0
  name   = "write-flow-logs"
  role   = aws_iam_role.flow_logs[0].id
  policy = data.aws_iam_policy_document.flow_logs.json
}

# Turn on flow logs for all traffic (accepted and rejected) in the VPC.
resource "aws_flow_log" "this" {
  count = var.enable_flow_logs ? 1 : 0

  vpc_id               = aws_vpc.this.id
  traffic_type         = "ALL" # log accepted and rejected traffic
  log_destination_type = "cloud-watch-logs"
  log_destination      = aws_cloudwatch_log_group.flow_logs[0].arn
  iam_role_arn         = aws_iam_role.flow_logs[0].arn
  tags                 = merge(var.tags, { Name = "${var.name}-flow-log" })
}

# ---------------------------------------------------------------- VPC endpoints
# S3 gateway endpoint (free): S3 traffic, including ECR image layers, stays
# inside AWS instead of going through the NAT gateway.
resource "aws_vpc_endpoint" "s3" {
  count = var.enable_vpc_endpoints ? 1 : 0

  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = aws_route_table.private[*].id
  tags              = merge(var.tags, { Name = "${var.name}-vpce-s3" })
}

# Security group for the interface endpoints below.
resource "aws_security_group" "endpoints" {
  count = var.enable_vpc_endpoints ? 1 : 0

  name        = "${var.name}-sg-vpce"
  description = "HTTPS from inside the VPC to interface endpoints"
  vpc_id      = aws_vpc.this.id
  tags        = merge(var.tags, { Name = "${var.name}-sg-vpce" })
}

# Allow HTTPS from anywhere inside the VPC to the endpoints.
resource "aws_vpc_security_group_ingress_rule" "endpoints_https" {
  count = var.enable_vpc_endpoints ? 1 : 0

  security_group_id = aws_security_group.endpoints[0].id
  description       = "HTTPS from the VPC"
  cidr_ipv4         = var.cidr_block
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}

locals {
  interface_endpoints = var.enable_vpc_endpoints ? toset(["ecr.api", "ecr.dkr", "sts", "logs", "secretsmanager"]) : toset([])
}

# Interface endpoints so nodes reach ECR (image pulls), STS (IRSA), CloudWatch Logs
# and Secrets Manager privately. private_dns_enabled keeps the normal AWS hostnames working.
resource "aws_vpc_endpoint" "interface" {
  for_each = local.interface_endpoints

  vpc_id              = aws_vpc.this.id
  service_name        = "com.amazonaws.${data.aws_region.current.region}.${each.key}"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.endpoints[0].id]
  private_dns_enabled = true # normal AWS hostnames resolve to the endpoint
  tags                = merge(var.tags, { Name = "${var.name}-vpce-${replace(each.key, ".", "-")}" })
}
