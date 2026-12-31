# -----------------------------------------------------------------------------
# Workload Permission Boundary (Hard Ceiling Against IAM Privilege Escalation)
# -----------------------------------------------------------------------------
data "aws_iam_policy_document" "boundary" {
  statement {
    sid       = "AllowWorkloadDataPlaneReadOnly"
    effect    = "Allow"
    actions   = ["ssm:GetParameter", "ssm:GetParameters", "kms:Decrypt", "s3:GetObject"]
    resources = var.boundary_resource_arns
  }

  statement {
    sid    = "DenyPrivilegeEscalation"
    effect = "Deny"
    actions = [
      "iam:*",
      "organizations:*",
      "sts:AssumeRole",
      "kms:Create*",
      "kms:Put*",
      "kms:ScheduleKeyDeletion",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_policy" "boundary" {
  name        = "${var.cluster_name}-${var.workload_name}-boundary"
  description = "Permission boundary preventing IAM escalation for EKS workload ${var.workload_name}"
  policy      = data.aws_iam_policy_document.boundary.json
}

# -----------------------------------------------------------------------------
# EKS Pod Identity Role & Scoped Association (Zero Static Credentials)
# -----------------------------------------------------------------------------
data "aws_iam_policy_document" "pod_identity_assume" {
  statement {
    sid     = "AllowEKSPodIdentity"
    effect  = "Allow"
    actions = ["sts:AssumeRole", "sts:TagSession"]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "workload" {
  name                 = "${var.cluster_name}-${var.workload_name}-pod-id"
  assume_role_policy   = data.aws_iam_policy_document.pod_identity_assume.json
  permissions_boundary = aws_iam_policy.boundary.arn
  max_session_duration = 3600
}

resource "aws_iam_role_policy" "workload" {
  name   = "${var.workload_name}-least-privilege"
  role   = aws_iam_role.workload.id
  policy = var.inline_policy_json
}

resource "aws_eks_pod_identity_association" "this" {
  cluster_name    = var.cluster_name
  namespace       = var.namespace
  service_account = var.service_account
  role_arn        = aws_iam_role.workload.arn
}
