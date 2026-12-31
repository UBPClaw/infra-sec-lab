output "tfstate_bucket_name" {
  description = "S3 bucket name for Terraform remote state (use_lockfile = true)."
  value       = aws_s3_bucket.tfstate.id
}

output "evidence_bucket_name" {
  description = "S3 Object Lock bucket for SOC 2 compliance evidence bundles."
  value       = aws_s3_bucket.evidence.id
}

output "bootstrap_kms_key_arn" {
  description = "KMS CMK ARN encrypting remote state and compliance evidence."
  value       = aws_kms_key.bootstrap.arn
}

output "github_plan_role_arn" {
  description = "IAM role ARN assumed by GitHub Actions via OIDC for terraform plan."
  value       = aws_iam_role.github_plan.arn
}

output "github_evidence_writer_role_arn" {
  description = "IAM role ARN assumed by GitHub Actions on main to upload signed evidence."
  value       = aws_iam_role.github_evidence_writer.arn
}
