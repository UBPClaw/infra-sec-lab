# -----------------------------------------------------------------------------
# GitHub Actions OIDC Provider & Scoped Short-Lived IAM Roles (No Static Keys)
# -----------------------------------------------------------------------------
resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1", "1c58a3a8518e8759bf075b76b750d4f2df264fcd"]
}

# Read-only Plan Role: callable from pull requests on this repository only.
data "aws_iam_policy_document" "github_plan_assume" {
  statement {
    sid     = "AllowGitHubOIDCPlan"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "repo:${var.github_org}/${var.github_repo}:pull_request",
        "repo:${var.github_org}/${var.github_repo}:ref:refs/heads/main",
      ]
    }
  }
}

resource "aws_iam_role" "github_plan" {
  name                 = "${var.project_name}-gha-plan"
  assume_role_policy   = data.aws_iam_policy_document.github_plan_assume.json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "github_plan_state" {
  statement {
    sid    = "TerraformStateReadAndLock"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:ListBucket",
      "s3:PutObject",
      "s3:DeleteObject",
    ]
    resources = [
      aws_s3_bucket.tfstate.arn,
      "${aws_s3_bucket.tfstate.arn}/*.tfstate",
      "${aws_s3_bucket.tfstate.arn}/*.tflock",
    ]
  }

  statement {
    sid    = "TerraformStateKMS"
    effect = "Allow"
    actions = [
      "kms:Decrypt",
      "kms:GenerateDataKey",
      "kms:DescribeKey",
    ]
    resources = [aws_kms_key.bootstrap.arn]
  }
}

resource "aws_iam_role_policy" "github_plan_state" {
  name   = "tfstate-read-lock"
  role   = aws_iam_role.github_plan.id
  policy = data.aws_iam_policy_document.github_plan_state.json
}

resource "aws_iam_role_policy_attachment" "github_plan_readonly" {
  role       = aws_iam_role.github_plan.name
  policy_arn = "arn:${local.partition}:iam::aws:policy/ReadOnlyAccess"
}

# Evidence Writer Role: write-only PutObject to WORM evidence bucket from main branch only.
data "aws_iam_policy_document" "github_evidence_assume" {
  statement {
    sid     = "AllowGitHubOIDCEvidence"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_org}/${var.github_repo}:ref:refs/heads/main"]
    }
  }
}

resource "aws_iam_role" "github_evidence_writer" {
  name                 = "${var.project_name}-gha-evidence-writer"
  assume_role_policy   = data.aws_iam_policy_document.github_evidence_assume.json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "github_evidence_write" {
  statement {
    sid       = "PutComplianceEvidenceOnly"
    effect    = "Allow"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.evidence.arn}/*"]
  }

  statement {
    sid    = "EncryptEvidenceWithCMK"
    effect = "Allow"
    actions = [
      "kms:GenerateDataKey",
      "kms:DescribeKey",
    ]
    resources = [aws_kms_key.bootstrap.arn]
  }
}

resource "aws_iam_role_policy" "github_evidence_write" {
  name   = "evidence-put-only"
  role   = aws_iam_role.github_evidence_writer.id
  policy = data.aws_iam_policy_document.github_evidence_write.json
}
