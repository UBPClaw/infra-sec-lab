data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

data "aws_region" "current" {}

locals {
  name_prefix  = "${var.project_name}-${var.environment}"
  cluster_name = "${local.name_prefix}-eks"
  account_id   = data.aws_caller_identity.current.account_id
  partition    = data.aws_partition.current.partition
  region       = data.aws_region.current.region
}

# -----------------------------------------------------------------------------
# Environment KMS CMK (EKS Secrets, EBS Volumes, CloudWatch Logs)
# -----------------------------------------------------------------------------
data "aws_iam_policy_document" "env_kms" {
  # checkov:skip=CKV_AWS_109:KMS key policy resource "*" scopes strictly to this CMK (required by AWS KMS)
  # checkov:skip=CKV_AWS_111:KMS key policy resource "*" scopes strictly to this CMK (required by AWS KMS)
  # checkov:skip=CKV_AWS_356:KMS key policy resource "*" scopes strictly to this CMK (required by AWS KMS)
  statement {
    sid       = "EnableAccountRootAdministration"
    effect    = "Allow"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:${local.partition}:iam::${local.account_id}:root"]
    }
  }

  statement {
    sid    = "AllowCloudWatchLogsEncryption"
    effect = "Allow"
    actions = [
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:DescribeKey",
    ]
    resources = ["*"]

    principals {
      type        = "Service"
      identifiers = ["logs.${local.region}.amazonaws.com"]
    }

    condition {
      test     = "ArnLike"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = ["arn:${local.partition}:logs:${local.region}:${local.account_id}:*"]
    }
  }
}

resource "aws_kms_key" "env" {
  description             = "CMK for ${local.name_prefix} EKS secrets, EBS volumes, and logs"
  deletion_window_in_days = 30
  enable_key_rotation     = true
  policy                  = data.aws_iam_policy_document.env_kms.json
}

resource "aws_kms_alias" "env" {
  name          = "alias/${local.name_prefix}-security"
  target_key_id = aws_kms_key.env.key_id
}

# -----------------------------------------------------------------------------
# Private VPC + Endpoints + Encrypted Flow Logs
# -----------------------------------------------------------------------------
module "vpc" {
  source = "../../modules/vpc-private"

  name                 = local.name_prefix
  vpc_cidr             = var.vpc_cidr
  azs                  = var.azs
  private_subnet_cidrs = var.private_subnet_cidrs
  cluster_name         = local.cluster_name
  kms_key_arn          = aws_kms_key.env.arn
}

# -----------------------------------------------------------------------------
# Hardened Private EKS Cluster
# -----------------------------------------------------------------------------
module "eks" {
  source = "../../modules/eks-hardened"

  cluster_name       = local.cluster_name
  kubernetes_version = var.kubernetes_version
  vpc_id             = module.vpc.vpc_id
  vpc_cidr           = module.vpc.vpc_cidr
  private_subnet_ids = module.vpc.private_subnet_ids
  kms_key_arn        = aws_kms_key.env.arn
}

# -----------------------------------------------------------------------------
# Example Least-Privilege Workload Identity (EKS Pod Identity)
# -----------------------------------------------------------------------------
data "aws_iam_policy_document" "payments_workload" {
  statement {
    sid       = "ReadScopedAppParametersOnly"
    effect    = "Allow"
    actions   = ["ssm:GetParameter", "ssm:GetParameters"]
    resources = ["arn:${local.partition}:ssm:${local.region}:${local.account_id}:parameter/${var.project_name}/${var.environment}/payments/*"]
  }

  statement {
    sid       = "DecryptWithEnvCMKOnly"
    effect    = "Allow"
    actions   = ["kms:Decrypt"]
    resources = [aws_kms_key.env.arn]
  }
}

module "payments_identity" {
  source = "../../modules/iam-workload-identity"

  cluster_name       = module.eks.cluster_name
  workload_name      = "payments-api"
  namespace          = "payments"
  service_account    = "payments-api-sa"
  inline_policy_json = data.aws_iam_policy_document.payments_workload.json
  boundary_resource_arns = [
    "arn:${local.partition}:ssm:${local.region}:${local.account_id}:parameter/${var.project_name}/${var.environment}/payments/*",
    aws_kms_key.env.arn,
  ]
}
