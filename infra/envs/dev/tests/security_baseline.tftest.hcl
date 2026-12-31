mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
      arn        = "arn:aws:sts::123456789012:assumed-role/ci-test/session"
      user_id    = "AROAEXAMPLE:session"
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "us-west-2"
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

run "verify_dev_root_kms_and_composition" {
  command = plan

  assert {
    condition     = aws_kms_key.env.enable_key_rotation == true
    error_message = "Environment KMS CMK must enable automatic key rotation."
  }

  assert {
    condition     = aws_kms_key.env.deletion_window_in_days == 30
    error_message = "Environment KMS CMK must enforce a 30-day deletion window."
  }

  assert {
    condition     = output.eks_cluster_name == "infra-sec-lab-dev-eks"
    error_message = "Unexpected EKS cluster name composition."
  }
}

run "verify_vpc_private_module_invariants" {
  command = plan

  module {
    source = "../../modules/vpc-private"
  }

  variables {
    name                 = "test-sec"
    vpc_cidr             = "10.20.0.0/16"
    azs                  = ["us-west-2a", "us-west-2b"]
    private_subnet_cidrs = ["10.20.10.0/24", "10.20.20.0/24"]
    cluster_name         = "test-sec-eks"
    kms_key_arn          = "arn:aws:kms:us-west-2:123456789012:key/11111111-2222-3333-4444-555555555555"
  }

  assert {
    condition     = alltrue([for s in aws_subnet.private : s.map_public_ip_on_launch == false])
    error_message = "Private subnets must never auto-assign public IPv4 addresses."
  }

  assert {
    condition     = aws_flow_log.this.traffic_type == "ALL"
    error_message = "VPC Flow Logs must capture ALL traffic."
  }

  assert {
    condition     = aws_cloudwatch_log_group.flow_logs.retention_in_days >= 365
    error_message = "VPC Flow Logs retention must be at least 365 days."
  }
}

run "verify_eks_hardened_module_invariants" {
  command = plan

  module {
    source = "../../modules/eks-hardened"
  }

  variables {
    cluster_name       = "test-sec-eks"
    kubernetes_version = "1.31"
    vpc_id             = "vpc-0123456789abcdef0"
    vpc_cidr           = "10.20.0.0/16"
    private_subnet_ids = ["subnet-0123456789abcdef0", "subnet-0123456789abcdef1"]
    kms_key_arn        = "arn:aws:kms:us-west-2:123456789012:key/11111111-2222-3333-4444-555555555555"
  }

  assert {
    condition     = aws_eks_cluster.this.vpc_config[0].endpoint_public_access == false
    error_message = "EKS public API endpoint must be disabled."
  }

  assert {
    condition     = aws_eks_cluster.this.vpc_config[0].endpoint_private_access == true
    error_message = "EKS private API endpoint must be enabled."
  }

  assert {
    condition     = aws_eks_cluster.this.access_config[0].authentication_mode == "API"
    error_message = "EKS must enforce API authentication mode (disable legacy aws-auth ConfigMap)."
  }

  assert {
    condition     = aws_eks_cluster.this.access_config[0].bootstrap_cluster_creator_admin_permissions == false
    error_message = "Implicit cluster creator admin permissions must be disabled."
  }

  assert {
    condition     = length(aws_eks_cluster.this.enabled_cluster_log_types) == 5
    error_message = "All 5 EKS control-plane log types must be enabled."
  }

  assert {
    condition     = contains(aws_eks_cluster.this.encryption_config[0].resources, "secrets")
    error_message = "Kubernetes secrets must be KMS-encrypted at rest."
  }

  assert {
    condition     = aws_launch_template.node.metadata_options[0].http_tokens == "required"
    error_message = "Worker nodes must enforce IMDSv2 (http_tokens = required)."
  }

  assert {
    condition     = aws_launch_template.node.metadata_options[0].http_put_response_hop_limit == 1
    error_message = "Worker nodes must set IMDS hop limit to 1 to block pod access to node credentials."
  }

  assert {
    condition     = aws_launch_template.node.block_device_mappings[0].ebs[0].encrypted == "true"
    error_message = "Worker node root EBS volumes must be encrypted."
  }
}
