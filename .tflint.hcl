plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

plugin "aws" {
  enabled = true
  version = "0.37.0" # bump to the latest release when you install tflint
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}
