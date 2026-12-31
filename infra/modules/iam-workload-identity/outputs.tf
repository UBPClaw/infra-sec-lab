output "role_arn" {
  description = "Least-privilege IAM role ARN bound via EKS Pod Identity."
  value       = aws_iam_role.workload.arn
}

output "association_arn" {
  description = "EKS Pod Identity association ARN."
  value       = aws_eks_pod_identity_association.this.association_arn
}
