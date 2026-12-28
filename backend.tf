terraform {
  # S3 is the only configured backend. Supply backend.hcl with terraform init.
  backend "s3" {}
}
