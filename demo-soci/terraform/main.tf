variable "aws_region" {
  description = "Region where the soci-demo ECR repo lives."
  type        = string
  default     = "us-east-1"
}

variable "repo_filter" {
  description = "repo:tag filter for images to auto-index. Scoped to the demo repo only."
  type        = string
  default     = "soci-demo:*"

  validation {
    condition     = !startswith(var.repo_filter, "*")
    error_message = "repo_filter must not start with '*' - scope it to a named repository so the generator Lambda's IAM stays narrow."
  }
}

# Official AWS SOCI Index Builder CloudFormation template.
# Pinned to an immutable commit SHA (upstream publishes no release tags) and
# verified against a reviewed SHA-256 below, so a mutated upstream or an
# on-path tamper of the fetch cannot inject unreviewed IAM into the account.
locals {
  soci_template_commit = "c6358fd4141ceb6ac67b49fff0aec0294b3d78aa"
  # SHA-256 of the reviewed template at that commit. Regenerate deliberately
  # when upgrading: curl -sSL <url> | shasum -a 256
  soci_template_sha256 = "e2c01d6915a6c370c06c05bd6e805f4ce475e5b3eacaad417f2a50bb627e0c80"
}

data "http" "soci_index_builder" {
  url = "https://raw.githubusercontent.com/awslabs/cfn-ecr-aws-soci-index-builder/${local.soci_template_commit}/templates/SociIndexBuilder.yml"
}

# Deploys two Lambdas + an EventBridge rule that, on each image push matching
# repo_filter, generates a SOCI index (v2) and pushes it back into the repo.
# Scoped to soci-demo:* so it never touches the app's nginx-ecs-dev repo.
resource "aws_cloudformation_stack" "soci_index_builder" {
  name          = "soci-index-builder"
  template_body = data.http.soci_index_builder.response_body
  capabilities  = ["CAPABILITY_IAM"]

  # Refuse to deploy if the fetched template does not match the reviewed hash.
  lifecycle {
    precondition {
      condition     = sha256(data.http.soci_index_builder.response_body) == local.soci_template_sha256
      error_message = "SOCI Index Builder template hash mismatch - refusing to deploy an unreviewed template."
    }
  }

  parameters = {
    SociRepositoryImageTagFilters = var.repo_filter
    SociIndexVersion              = "V2"
    # AWS-hosted Lambda deployment assets (same-region us-east-1 bucket).
    QSS3BucketName = "aws-quickstart"
    QSS3KeyPrefix  = "cfn-ecr-aws-soci-index-builder/"
  }
}

output "soci_stack_name" {
  description = "Name of the deployed SOCI Index Builder CloudFormation stack."
  value       = aws_cloudformation_stack.soci_index_builder.name
}
