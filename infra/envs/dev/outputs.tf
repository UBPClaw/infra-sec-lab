output "vpc_id" {
  description = "Private VPC ID."
  value       = module.vpc.vpc_id
}

output "eks_cluster_name" {
  description = "Hardened EKS cluster name."
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "Private EKS control plane endpoint."
  value       = module.eks.cluster_endpoint
}

output "payments_workload_role_arn" {
  description = "Least-privilege Pod Identity IAM role ARN for sample workload."
  value       = module.payments_identity.role_arn
}
