variable "name" {
  description = "Name prefix for VPC resources."
  type        = string
}

variable "vpc_cidr" {
  description = "Primary IPv4 CIDR block for the VPC."
  type        = string
  default     = "10.20.0.0/16"
}

variable "azs" {
  description = "Availability zones for private subnets (minimum 2 for EKS HA)."
  type        = list(string)

  validation {
    condition     = length(var.azs) >= 2
    error_message = "At least 2 availability zones are required for EKS."
  }
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private workload/control-plane subnets (one per AZ)."
  type        = list(string)

  validation {
    condition     = length(var.private_subnet_cidrs) >= 2
    error_message = "At least 2 private subnet CIDRs are required."
  }
}

variable "cluster_name" {
  description = "EKS cluster name for subnet discovery tags."
  type        = string
}

variable "enable_vpc_endpoints" {
  description = "Provision private AWS VPC endpoints (eliminates NAT Gateway and public internet egress)."
  type        = bool
  default     = true
}

variable "flow_logs_retention_days" {
  description = "CloudWatch Logs retention in days for VPC Flow Logs."
  type        = number
  default     = 365
}

variable "kms_key_arn" {
  description = "KMS CMK ARN for encrypting VPC Flow Logs CloudWatch Log Group."
  type        = string
}
