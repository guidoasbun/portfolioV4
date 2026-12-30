output "function_name" {
  description = "Name of the Lambda function"
  value       = aws_lambda_function.app.function_name
}

output "function_arn" {
  description = "ARN of the Lambda function"
  value       = aws_lambda_function.app.arn
}

output "cloudfront_domain_name" {
  description = "Domain name of the CloudFront distribution"
  value       = aws_cloudfront_distribution.app.domain_name
}

output "cloudfront_zone_id" {
  description = "Hosted zone ID of the CloudFront distribution (for Route 53 alias records)"
  value       = aws_cloudfront_distribution.app.hosted_zone_id
}
