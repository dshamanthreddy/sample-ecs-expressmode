# docker-workflows

Reusable GitHub Actions workflows for Docker delivery in AWS.

## What This Repository Accomplishes

This repository provides reusable workflows that let other repositories:

1. Discover all GitHub Environments configured in a repo.
2. Build a Docker image on an AWS CodeBuild-hosted runner.
3. Push that image to Amazon ECR using an immutable tag strategy.

Together, these workflows support a standardized build pipeline where each commit is published as a uniquely tagged container image.

## Workflows

### 1) fetch workflow (`.github/workflows/fetch.yml`)

Purpose:
- Calls the GitHub Environments API for the current repository.
- Extracts environment names.
- Returns them as a JSON array output (`envs`).

Trigger:
- `workflow_call` (reusable workflow only).

Required secret:
- `GH_TOKEN_RO`: GitHub token with read access to repository metadata/environments.

Output:
- `envs`: JSON array of environment names (for matrix jobs).

### 2) deploy workflow (`.github/workflows/build.yml`)

Purpose:
- Runs on a CodeBuild-managed GitHub Actions runner.
- Assumes an AWS role based on the target environment.
- Logs into Amazon ECR.
- Builds and pushes a Docker image tagged with the current commit SHA.
- Skips push if that immutable tag already exists in ECR.

Trigger:
- `workflow_call` (reusable workflow only).

Inputs:
- `environment` (required): environment key used to resolve AWS account and role.
- `app_dir` (required): path to Docker build context.
- `CODEBUILD_PROJECT_NAME` (optional, default `tf-small-arm`): CodeBuild project backing the runner.
- `aws_region` (optional, default `us-east-2`): AWS region for credentials and ECR.

Secrets:
- `GH_TOKEN_RO` (optional in this workflow, used for read-only Git operations).
- `GH_TOKEN_RW` (optional, currently reserved).

AWS/Repository requirements:
- Repository variable named `AWS_ACCOUNT_ID_<environment>` must exist
	(example: `AWS_ACCOUNT_ID_nm_dev`).
- IAM role must exist in the target account:
	`arn:aws:iam::<account_id>:role/gh-tf-spoke-role`.
- ECR repository name must match the GitHub repository name.

Produced image tag:
- `<ecr_registry>/<repo_name>:<github.sha>`
