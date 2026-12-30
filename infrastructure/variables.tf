variable "aws_region" {
  description = "AWS region for all resources"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Name of the project, used for resource naming and tagging"
  type        = string
  default     = "portfolio"
}

variable "environment" {
  description = "Deployment environment (e.g. prod, staging)"
  type        = string
  default     = "prod"
}

variable "github_repo" {
  description = "GitHub repository in format 'org/repo'"
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9._-]+/[a-zA-Z0-9._-]+$", var.github_repo))
    error_message = "github_repo must be in the format 'org/repo' (e.g. 'myorg/my-repo')."
  }
}

variable "domain_name" {
  description = "Public domain name for the portfolio site (e.g. example.com)"
  type        = string
}

variable "lambda_image_tag" {
  description = "Image tag (Git commit SHA) used to create the Lambda function. Empty means the Lambda and CloudFront resources don't exist. CI/CD manages the image after creation."
  type        = string
  default     = ""
}

variable "dns_target" {
  description = "Which host the domain points to: \"alb\" (ECS) or \"cloudfront\" (Lambda)"
  type        = string
  default     = "alb"

  validation {
    condition     = contains(["alb", "cloudfront"], var.dns_target)
    error_message = "dns_target must be \"alb\" or \"cloudfront\"."
  }

  validation {
    condition     = var.dns_target != "cloudfront" || var.lambda_image_tag != ""
    error_message = "dns_target can't be \"cloudfront\" until lambda_image_tag is set."
  }
}

variable "enable_ecs" {
  description = "Whether the ECS service, load balancer, VPC and Secrets Manager secrets exist"
  type        = bool
  default     = true

  validation {
    condition     = var.enable_ecs || var.dns_target == "cloudfront"
    error_message = "Set dns_target to \"cloudfront\" before disabling ECS, or the site goes offline."
  }
}
