variable "project_name" {
  description = "Name of the project, used for resource naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment (e.g. prod, staging)"
  type        = string
}

variable "domain_name" {
  description = "Root domain name (e.g. guido-asbun.com)"
  type        = string
}

variable "target_dns_name" {
  description = "DNS name the site's records point to (load balancer or CloudFront)"
  type        = string
}

variable "target_zone_id" {
  description = "Hosted zone ID of the target"
  type        = string
}

variable "evaluate_target_health" {
  description = "Whether Route 53 checks the target's health. Not supported for CloudFront."
  type        = bool
}
