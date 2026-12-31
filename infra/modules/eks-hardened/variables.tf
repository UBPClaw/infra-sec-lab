variable "cluster_name" {
  description = "Name of the hardened EKS cluster."
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes minor version for EKS control plane."
  type        = string
  default     = "1.31"
}

variable "vpc_id" {
  description = "VPC ID where the cluster will be deployed."
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR block permitted to communicate with the private EKS API endpoint."
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for the EKS control plane and worker nodes."
  type        = list(string)
}

variable "kms_key_arn" {
  description = "KMS CMK ARN for Kubernetes secrets encryption, EBS volumes, and control-plane logs."
  type        = string
}

variable "log_retention_days" {
  description = "CloudWatch log retention (days) for EKS control plane audit/API logs."
  type        = number
  default     = 365
}

variable "node_instance_types" {
  description = "EC2 instance types for the private managed node group."
  type        = list(string)
  default     = ["t3.medium"]
}

variable "node_desired_size" {
  description = "Desired worker node count."
  type        = number
  default     = 2
}

variable "node_min_size" {
  description = "Minimum worker node count."
  type        = number
  default     = 1
}

variable "node_max_size" {
  description = "Maximum worker node count."
  type        = number
  default     = 4
}

variable "access_entries" {
  description = "Map of IAM principal ARNs granted scoped EKS Access Entries (replaces aws-auth ConfigMap)."
  type = map(object({
    principal_arn = string
    policy_arn    = string
    access_scope = object({
      type       = string
      namespaces = optional(list(string), [])
    })
  }))
  default = {}
}
