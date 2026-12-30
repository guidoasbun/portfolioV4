################################################################################
# CloudFront Distribution
################################################################################

data "aws_cloudfront_cache_policy" "disabled" {
  name = "Managed-CachingDisabled"
}

data "aws_cloudfront_cache_policy" "optimized" {
  name = "Managed-CachingOptimized"
}

data "aws_cloudfront_origin_request_policy" "all_viewer_except_host" {
  name = "Managed-AllViewerExceptHostHeader"
}

# Optimized images vary by URL, size and the formats the browser accepts
resource "aws_cloudfront_cache_policy" "images" {
  name        = "${local.name}-images"
  min_ttl     = 0
  default_ttl = 14400
  max_ttl     = 31536000

  parameters_in_cache_key_and_forwarded_to_origin {
    query_strings_config {
      query_string_behavior = "all"
    }

    headers_config {
      header_behavior = "whitelist"
      headers {
        items = ["Accept"]
      }
    }

    cookies_config {
      cookie_behavior = "none"
    }
  }
}

locals {
  lambda_origin = "lambda"
  assets_origin = "assets"
  static_group  = "static-with-fallback"
}

resource "aws_cloudfront_distribution" "app" {
  enabled         = true
  comment         = local.name
  aliases         = var.aliases
  http_version    = "http2and3"
  price_class     = "PriceClass_100"
  is_ipv6_enabled = true

  origin {
    origin_id   = local.lambda_origin
    domain_name = replace(replace(aws_lambda_function_url.app.function_url, "https://", ""), "/", "")

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
      origin_read_timeout    = 30
    }

    custom_header {
      name  = "x-origin-verify"
      value = random_password.origin_verify.result
    }
  }

  # CI/CD uploads each build's /_next/static files here before switching the
  # function over, so pages opened before a deploy keep working after it.
  origin {
    origin_id   = local.assets_origin
    domain_name = var.s3_bucket_regional_domain_name

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  # If a static file isn't in S3, get it from the function
  origin_group {
    origin_id = local.static_group

    failover_criteria {
      status_codes = [403, 404, 500, 502, 503, 504]
    }

    member {
      origin_id = local.assets_origin
    }

    member {
      origin_id = local.lambda_origin
    }
  }

  # Pages, admin and API: never cached, so edits show up immediately
  default_cache_behavior {
    target_origin_id         = local.lambda_origin
    viewer_protocol_policy   = "redirect-to-https"
    allowed_methods          = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
    cached_methods           = ["GET", "HEAD"]
    compress                 = true
    cache_policy_id          = data.aws_cloudfront_cache_policy.disabled.id
    origin_request_policy_id = data.aws_cloudfront_origin_request_policy.all_viewer_except_host.id
  }

  # Build output with content-hashed filenames
  ordered_cache_behavior {
    path_pattern           = "/_next/static/*"
    target_origin_id       = local.static_group
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true
    cache_policy_id        = data.aws_cloudfront_cache_policy.optimized.id
  }

  ordered_cache_behavior {
    path_pattern           = "/_next/image*"
    target_origin_id       = local.lambda_origin
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    cache_policy_id        = aws_cloudfront_cache_policy.images.id
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    acm_certificate_arn      = var.certificate_arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }

  tags = {
    Name = local.name
  }
}
