################################################################################
# GitHub Actions OIDC Provider
################################################################################

resource "aws_iam_openid_connect_provider" "github_actions" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

################################################################################
# IAM Role for GitHub Actions
################################################################################

data "aws_iam_policy_document" "github_actions_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github_actions.arn]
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

resource "aws_iam_role" "github_actions" {
  name               = "${var.project_name}-${var.environment}-github-actions-role"
  assume_role_policy = data.aws_iam_policy_document.github_actions_assume_role.json

  tags = {
    Name = "${var.project_name}-${var.environment}-github-actions-role"
  }
}

################################################################################
# IAM Policy - ECR Push, ECS Deploy, Lambda Deploy
################################################################################

data "aws_iam_policy_document" "github_actions_policy" {
  # ECR push permissions
  statement {
    sid    = "ECRAuth"
    effect = "Allow"
    actions = [
      "ecr:GetAuthorizationToken",
    ]
    resources = ["*"]
  }

  # Signed-in pulls from public.ecr.aws, which throttles anonymous ones
  statement {
    sid    = "ECRPublicAuth"
    effect = "Allow"
    actions = [
      "ecr-public:GetAuthorizationToken",
      "sts:GetServiceBearerToken",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "ECRPush"
    effect = "Allow"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:GetDownloadUrlForLayer",
      "ecr:BatchGetImage",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
    ]
    resources = [var.ecr_repository_arn]
  }

  # ECS deploy permissions - scoped to specific cluster/service
  dynamic "statement" {
    for_each = var.ecs[*]
    content {
      sid    = "ECSServiceDeploy"
      effect = "Allow"
      actions = [
        "ecs:UpdateService",
        "ecs:DescribeServices",
      ]
      resources = [statement.value.service_arn]
    }
  }

  dynamic "statement" {
    for_each = var.ecs[*]
    content {
      sid    = "ECSTaskOperations"
      effect = "Allow"
      actions = [
        "ecs:ListTasks",
        "ecs:DescribeTasks",
      ]
      resources = ["*"]
      condition {
        test     = "ArnEquals"
        variable = "ecs:cluster"
        values   = [statement.value.cluster_arn]
      }
    }
  }

  # RegisterTaskDefinition and DescribeTaskDefinition cannot be scoped to a specific resource
  dynamic "statement" {
    for_each = var.ecs[*]
    content {
      sid    = "ECSTaskDefinition"
      effect = "Allow"
      actions = [
        "ecs:RegisterTaskDefinition",
        "ecs:DescribeTaskDefinition",
      ]
      resources = ["*"]
    }
  }

  # IAM PassRole for ECS task roles
  dynamic "statement" {
    for_each = var.ecs[*]
    content {
      sid       = "PassRole"
      effect    = "Allow"
      actions   = ["iam:PassRole"]
      resources = statement.value.role_arns
    }
  }

  # Lambda deploy permissions
  dynamic "statement" {
    for_each = var.lambda_function_arn[*]
    content {
      sid    = "LambdaDeploy"
      effect = "Allow"
      actions = [
        "lambda:UpdateFunctionCode",
        "lambda:GetFunction",
        "lambda:GetFunctionConfiguration",
      ]
      resources = [statement.value]
    }
  }

  # Upload of build output served by CloudFront
  statement {
    sid       = "StaticAssetsUpload"
    effect    = "Allow"
    actions   = ["s3:PutObject"]
    resources = ["${var.s3_bucket_arn}/_next/static/*"]
  }
}

resource "aws_iam_role_policy" "github_actions" {
  name   = "${var.project_name}-${var.environment}-github-actions-policy"
  role   = aws_iam_role.github_actions.id
  policy = data.aws_iam_policy_document.github_actions_policy.json
}
