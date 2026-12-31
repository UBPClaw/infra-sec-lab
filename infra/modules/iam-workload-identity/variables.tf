variable "cluster_name" {
  description = "EKS cluster name where the Pod Identity association is bound."
  type        = string
}

variable "workload_name" {
  description = "Short workload name used for IAM role naming."
  type        = string
}

variable "namespace" {
  description = "Kubernetes namespace allowed to assume the workload IAM role."
  type        = string
}

variable "service_account" {
  description = "Kubernetes ServiceAccount name allowed to assume the workload IAM role."
  type        = string
}

variable "inline_policy_json" {
  description = "Least-privilege IAM policy document JSON scoped to this workload's required AWS actions."
  type        = string
}

variable "boundary_resource_arns" {
  description = "Explicit resource ARNs permitted within the workload IAM permission boundary."
  type        = list(string)
}
