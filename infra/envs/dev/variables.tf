variable "aws_region" {
  description = "AWS deployment region."
  type        = string
  default     = "us-west-2"
}

variable "project_name" {
  description = "Project prefix for naming and tags."
  type        = string
  default     = "infra-sec-lab"
}

variable "environment" {
  description = "Environment name."
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "Primary CIDR block for the private VPC."
  type        = string
  default     = "10.20.0.0/16"
}

variable "azs" {
  description = "Availability zones for private subnets."
  type        = list(string)
  default     = ["us-west-2a", "us-west-2b"]
}

variable "private_subnet_cidrs" {
  description = "Private subnet CIDRs aligned with azs."
  type        = list(string)
  default     = ["10.20.10.0/24", "10.20.20.0/24"]
}

variable "kubernetes_version" {
  description = "EKS Kubernetes version."
  type        = string
  default     = "1.31"
}
