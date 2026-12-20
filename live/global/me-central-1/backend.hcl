# ======================================================================
# Read and write state as the nextgen-terraform role, not the caller's own identity.
assume_role = {
  role_arn = "arn:aws:iam::123456789012:role/nextgen-terraform"
}
