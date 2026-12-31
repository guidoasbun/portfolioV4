aws_region   = "us-east-1"
project_name = "portfolio"
environment  = "prod"
domain_name  = "guido-asbun.com"

# GitHub repository for OIDC trust (format: org/repo)
github_repo = "guidoasbun/portfolioV4"

# Hosting: see "Hosting" in README.md before changing these
lambda_image_tag = "10ae50b3c542023a810952207347cf64c8f51341"
dns_target       = "cloudfront"
enable_ecs       = false
