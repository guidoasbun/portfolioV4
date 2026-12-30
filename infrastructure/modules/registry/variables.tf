variable "project_name" {
  description = "Name of the project, used for resource naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment (e.g. prod, staging)"
  type        = string
}

variable "aws_region" {
  description = "AWS region of the Lambda functions allowed to pull images"
  type        = string
}
