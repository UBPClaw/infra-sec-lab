# Configure via `terraform init -backend-config=...` after running infra/bootstrap.
# Uses Terraform 1.10+ native S3 state locking (no DynamoDB table required).
terraform {
  backend "s3" {
    key          = "envs/dev/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}
