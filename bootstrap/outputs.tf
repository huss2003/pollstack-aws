output "state_bucket_name" {
  description = "Bucket name to put in infra/backend.hcl."
  value       = aws_s3_bucket.state.id
}

output "region" {
  description = "Region of the state bucket, also for infra/backend.hcl."
  value       = var.region
}
