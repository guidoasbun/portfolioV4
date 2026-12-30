variable "project_name" {
  description = "Name of the project, used for resource naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment (e.g. prod, staging)"
  type        = string
}

variable "ecr_repository_arn" {
  description = "ARN of the ECR repository for image push permissions"
  type        = string
}

variable "s3_bucket_arn" {
  description = "ARN of the S3 bucket that receives static build output"
  type        = string
}

variable "ecs" {
  description = "ECS resources CI/CD may deploy to, or null when ECS is disabled"
  type = object({
    cluster_arn = string
    service_arn = string
    role_arns   = list(string)
  })
  default = null
}

variable "lambda_function_arn" {
  description = "ARN of the Lambda function CI/CD may deploy to, or null when it isn't enabled"
  type        = string
  default     = null
}

variable "github_org" {
  description = "GitHub organization or username"
  type        = string
}

variable "github_repo" {
  description = "GitHub repository name (without org prefix)"
  type        = string
}
