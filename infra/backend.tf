# Partial configuration: bucket, key and region come from backend.hcl
# (see backend.hcl.example), so no account detail is committed.
terraform {
  backend "s3" {}
}
