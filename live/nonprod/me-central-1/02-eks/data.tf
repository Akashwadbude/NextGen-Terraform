data "aws_caller_identity" "current" {}

data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = var.state_bucket
    key    = "nonprod/me-central-1/01-network/terraform.tfstate"
    region = var.region
  }
}

locals {
  network = data.terraform_remote_state.network.outputs
}
