terraform {
  required_version = ">= 1.9.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.28"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

################################################################################
# Route 53 Zone (data source - already exists in your account)
################################################################################

data "aws_route53_zone" "main" {
  name         = var.domain_name
  private_zone = false
}

################################################################################
# ACM Certificate (covers apex + www, validated via DNS)
################################################################################

resource "aws_acm_certificate" "main" {
  domain_name               = var.domain_name
  subject_alternative_names = ["www.${var.domain_name}"]
  validation_method         = "DNS"

  tags = {
    Name = "${var.project_name}-${var.environment}-cert"
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_route53_record" "cert_validation" {
  for_each = {
    for dvo in aws_acm_certificate.main.domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  }

  allow_overwrite = true
  name            = each.value.name
  records         = [each.value.record]
  ttl             = 60
  type            = each.value.type
  zone_id         = data.aws_route53_zone.main.zone_id
}

resource "aws_acm_certificate_validation" "main" {
  certificate_arn         = aws_acm_certificate.main.arn
  validation_record_fqdns = [for record in aws_route53_record.cert_validation : record.fqdn]
}

################################################################################
# Hosting
#
# The site can run on ECS (behind the load balancer), on Lambda (behind
# CloudFront), or on both at once while moving between them. See README.md.
################################################################################

locals {
  serverless_enabled = var.lambda_image_tag != ""
  site_domains       = [var.domain_name, "www.${var.domain_name}"]
}

module "registry" {
  source = "./modules/registry"

  project_name = var.project_name
  environment  = var.environment
  aws_region   = var.aws_region
}

module "networking" {
  source = "./modules/networking"
  count  = var.enable_ecs ? 1 : 0

  project_name    = var.project_name
  environment     = var.environment
  certificate_arn = aws_acm_certificate_validation.main.certificate_arn
}

module "secrets" {
  source = "./modules/secrets"
  count  = var.enable_ecs ? 1 : 0

  project_name = var.project_name
  environment  = var.environment
}

module "compute" {
  source = "./modules/compute"
  count  = var.enable_ecs ? 1 : 0

  project_name = var.project_name
  environment  = var.environment
  aws_region   = var.aws_region

  vpc_id                = module.networking[0].vpc_id
  subnet_ids            = module.networking[0].public_subnet_ids
  ecs_security_group_id = module.networking[0].ecs_security_group_id
  alb_target_group_arn  = module.networking[0].alb_target_group_arn
  alb_listener_arn      = module.networking[0].alb_listener_arn

  ecr_repository_url    = module.registry.repository_url
  dynamodb_table_arn    = module.storage.dynamodb_table_arn
  dynamodb_table_name   = module.storage.dynamodb_table_name
  s3_bucket_arn         = module.storage.s3_bucket_arn
  s3_bucket_name        = module.storage.s3_bucket_name
  secret_arns           = module.secrets[0].all_secret_arns
  cognito_user_pool_arn = module.auth.user_pool_arn
  cognito_user_pool_id  = module.auth.user_pool_id
}

module "serverless" {
  source = "./modules/serverless"
  count  = local.serverless_enabled ? 1 : 0

  project_name = var.project_name
  environment  = var.environment

  ecr_repository_url = module.registry.repository_url
  image_tag          = var.lambda_image_tag

  aliases         = local.site_domains
  certificate_arn = aws_acm_certificate_validation.main.certificate_arn

  dynamodb_table_arn             = module.storage.dynamodb_table_arn
  dynamodb_table_name            = module.storage.dynamodb_table_name
  s3_bucket_arn                  = module.storage.s3_bucket_arn
  s3_bucket_name                 = module.storage.s3_bucket_name
  s3_bucket_regional_domain_name = module.storage.s3_bucket_regional_domain_name
  cognito_user_pool_id           = module.auth.user_pool_id
  cognito_client_id              = module.auth.client_id
}

################################################################################
# DNS Records (A records pointing the domain at the active host)
################################################################################

module "dns" {
  source = "./modules/dns"

  project_name = var.project_name
  environment  = var.environment
  domain_name  = var.domain_name

  target_dns_name        = var.dns_target == "cloudfront" ? module.serverless[0].cloudfront_domain_name : module.networking[0].alb_dns_name
  target_zone_id         = var.dns_target == "cloudfront" ? module.serverless[0].cloudfront_zone_id : module.networking[0].alb_zone_id
  evaluate_target_health = var.dns_target == "alb"
}

################################################################################
# Storage Module
################################################################################

module "storage" {
  source = "./modules/storage"

  project_name = var.project_name
  environment  = var.environment

  # The CloudFront domain is included so admin uploads can be tested on it
  allowed_origins = concat(
    [for domain in local.site_domains : "https://${domain}"],
    ["http://localhost:3000"],
    [for app in module.serverless : "https://${app.cloudfront_domain_name}"],
  )
}

################################################################################
# Auth Module
################################################################################

module "auth" {
  source = "./modules/auth"

  project_name = var.project_name
  environment  = var.environment
}

################################################################################
# CI/CD Module
################################################################################

module "cicd" {
  source = "./modules/cicd"

  project_name = var.project_name
  environment  = var.environment

  ecr_repository_arn = module.registry.repository_arn
  s3_bucket_arn      = module.storage.s3_bucket_arn

  ecs = var.enable_ecs ? {
    cluster_arn = module.compute[0].cluster_arn
    service_arn = module.compute[0].service_arn
    role_arns   = [module.compute[0].task_execution_role_arn, module.compute[0].task_role_arn]
  } : null

  lambda_function_arn = local.serverless_enabled ? module.serverless[0].function_arn : null

  github_org  = split("/", var.github_repo)[0]
  github_repo = split("/", var.github_repo)[1]
}
