variable "aws_region" {
  description = "AWS region for bootstrap state, OIDC, and compliance evidence resources."
  type        = string
  default     = "us-west-2"
}

variable "project_name" {
  description = "Short project identifier used for resource naming."
  type        = string
  default     = "infra-sec-lab"
}

variable "github_org" {
  description = "GitHub organization or username allowed to assume CI OIDC roles."
  type        = string
}

variable "github_repo" {
  description = "GitHub repository name allowed to assume CI OIDC roles."
  type        = string
  default     = "infra-sec-lab"
}

variable "evidence_retention_days" {
  description = "Object Lock retention period (days) for SOC 2 compliance evidence."
  type        = number
  default     = 365

  validation {
    condition     = var.evidence_retention_days >= 90
    error_message = "Compliance evidence retention must be at least 90 days."
  }
}

variable "evidence_lock_mode" {
  description = "S3 Object Lock mode: GOVERNANCE for sandbox/dev, COMPLIANCE for production audits."
  type        = string
  default     = "GOVERNANCE"

  validation {
    condition     = contains(["GOVERNANCE", "COMPLIANCE"], var.evidence_lock_mode)
    error_message = "evidence_lock_mode must be GOVERNANCE or COMPLIANCE."
  }
}
