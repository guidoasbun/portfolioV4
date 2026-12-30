locals {
  name = "${var.project_name}-${var.environment}-web"
}

################################################################################
# IAM - Execution Role
################################################################################

data "aws_iam_policy_document" "assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "app" {
  name               = "${local.name}-lambda-role"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json

  tags = {
    Name = "${local.name}-lambda-role"
  }
}

# Same data access as the ECS task role, plus writing its own logs
data "aws_iam_policy_document" "app" {
  statement {
    sid    = "Logs"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]
    resources = ["${aws_cloudwatch_log_group.app.arn}:*"]
  }

  statement {
    sid    = "DynamoDB"
    effect = "Allow"
    actions = [
      "dynamodb:GetItem",
      "dynamodb:PutItem",
      "dynamodb:UpdateItem",
      "dynamodb:DeleteItem",
      "dynamodb:Query",
      "dynamodb:Scan",
      "dynamodb:BatchGetItem",
      "dynamodb:BatchWriteItem",
    ]
    resources = [
      var.dynamodb_table_arn,
      "${var.dynamodb_table_arn}/index/*",
    ]
  }

  statement {
    sid    = "Assets"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject",
      "s3:ListBucket",
    ]
    resources = [
      var.s3_bucket_arn,
      "${var.s3_bucket_arn}/*",
    ]
  }
}

resource "aws_iam_role_policy" "app" {
  name   = "${local.name}-lambda-policy"
  role   = aws_iam_role.app.id
  policy = data.aws_iam_policy_document.app.json
}

################################################################################
# Lambda Function
################################################################################

resource "aws_cloudwatch_log_group" "app" {
  name              = "/aws/lambda/${local.name}"
  retention_in_days = 30

  tags = {
    Name = "${local.name}-logs"
  }
}

# CloudFront sends this on every origin request and the app rejects requests
# without it, so the function URL can't be used to go around CloudFront.
resource "random_password" "origin_verify" {
  length  = 48
  special = false
}

resource "aws_lambda_function" "app" {
  function_name = local.name
  role          = aws_iam_role.app.arn
  package_type  = "Image"
  image_uri     = "${var.ecr_repository_url}:${var.image_tag}"
  architectures = ["arm64"]
  memory_size   = var.memory_size
  timeout       = 30

  # Ceiling on parallel instances, and therefore on cost
  reserved_concurrent_executions = var.max_concurrency

  environment {
    variables = {
      NODE_ENV             = "production"
      CONFIG_SOURCE        = "env"
      COGNITO_USER_POOL_ID = var.cognito_user_pool_id
      COGNITO_CLIENT_ID    = var.cognito_client_id
      DYNAMODB_TABLE_NAME  = var.dynamodb_table_name
      S3_BUCKET_NAME       = var.s3_bucket_name
      S3_PUBLIC_URL        = "https://${var.s3_bucket_regional_domain_name}"
      ORIGIN_VERIFY_SECRET = random_password.origin_verify.result

      # Lambda Web Adapter: the app is ready once its port is open
      AWS_LWA_PORT                     = "3000"
      AWS_LWA_READINESS_CHECK_PROTOCOL = "tcp"
    }
  }

  # CI/CD deploys new images
  lifecycle {
    ignore_changes = [image_uri]
  }

  depends_on = [aws_iam_role_policy.app]

  tags = {
    Name = local.name
  }
}

################################################################################
# Function URL
#
# Uses auth type NONE because CloudFront's signed alternative (OAC) requires
# browsers to send a hash of every POST body, which would break the contact
# form, login and admin forms. ORIGIN_VERIFY_SECRET protects it instead.
################################################################################

resource "aws_lambda_function_url" "app" {
  function_name      = aws_lambda_function.app.function_name
  authorization_type = "NONE"
}

resource "aws_lambda_permission" "url" {
  statement_id           = "AllowFunctionUrl"
  action                 = "lambda:InvokeFunctionUrl"
  function_name          = aws_lambda_function.app.function_name
  principal              = "*"
  function_url_auth_type = "NONE"
}

resource "aws_lambda_permission" "url_invoke" {
  statement_id             = "AllowInvokeViaFunctionUrl"
  action                   = "lambda:InvokeFunction"
  function_name            = aws_lambda_function.app.function_name
  principal                = "*"
  invoked_via_function_url = true
}

################################################################################
# Warm-up - keeps one instance ready so visitors rarely hit a cold start.
# The app answers these with a cheap 403, which is expected.
################################################################################

resource "aws_cloudwatch_event_rule" "warmup" {
  name                = "${local.name}-warmup"
  description         = "Keeps one Lambda instance warm"
  schedule_expression = "rate(5 minutes)"
}

resource "aws_cloudwatch_event_target" "warmup" {
  rule = aws_cloudwatch_event_rule.warmup.name
  arn  = aws_lambda_function.app.arn
}

resource "aws_lambda_permission" "warmup" {
  statement_id  = "AllowWarmup"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.app.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.warmup.arn
}
