variable "project_name" {
  description = "Name of the project, used for resource naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment (e.g. prod, staging)"
  type        = string
}

variable "ecr_repository_url" {
  description = "URL of the ECR repository holding the application image"
  type        = string
}

variable "image_tag" {
  description = "Image tag used when the function is first created. CI/CD manages it afterwards."
  type        = string
}

variable "memory_size" {
  description = "Function memory in MB. CPU scales with it; 1769 MB equals one full vCPU."
  type        = number
  default     = 1769
}

variable "max_concurrency" {
  description = "Maximum number of function instances running at once"
  type        = number
  default     = 30
}

variable "aliases" {
  description = "Domain names served by the CloudFront distribution"
  type        = list(string)
}

variable "certificate_arn" {
  description = "ARN of the ACM certificate covering the aliases (must be in us-east-1)"
  type        = string
}

variable "dynamodb_table_arn" {
  description = "ARN of the DynamoDB table"
  type        = string
}

variable "dynamodb_table_name" {
  description = "Name of the DynamoDB table"
  type        = string
}

variable "s3_bucket_arn" {
  description = "ARN of the S3 assets bucket"
  type        = string
}

variable "s3_bucket_name" {
  description = "Name of the S3 assets bucket"
  type        = string
}

variable "s3_bucket_regional_domain_name" {
  description = "Regional domain name of the S3 assets bucket"
  type        = string
}

variable "cognito_user_pool_id" {
  description = "Cognito User Pool ID"
  type        = string
}

variable "cognito_client_id" {
  description = "Cognito User Pool Client ID"
  type        = string
}
