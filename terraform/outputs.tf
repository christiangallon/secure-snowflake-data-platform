###############################################################################
# outputs.tf
# Useful outputs for downstream automation (dbt, CI/CD, and the second
# Terraform apply that wires up the storage integration trust policy).
###############################################################################

output "raw_database" {
  description = "Name of the raw (bronze) database"
  value       = snowflake_database.raw.name
}

output "staging_database" {
  description = "Name of the staging (silver) database"
  value       = snowflake_database.staging.name
}

output "analytics_database" {
  description = "Name of the analytics (gold) database"
  value       = snowflake_database.analytics.name
}

output "transform_warehouse" {
  description = "Warehouse used by dbt transformations"
  value       = snowflake_warehouse.transform.name
}

output "s3_stage_bucket" {
  description = "S3 bucket backing the Snowflake external stage"
  value       = aws_s3_bucket.stage.id
}

output "snowflake_stage_role_arn" {
  description = "IAM role ARN assumed by the Snowflake storage integration"
  value       = aws_iam_role.snowflake_stage.arn
}

output "storage_integration_name" {
  description = "Name of the Snowflake storage integration"
  value       = snowflake_storage_integration.s3_stage.name
}

# On first apply, run: terraform output storage_integration_iam_user
# then feed the values into snowflake_iam_user_arn / snowflake_external_id.
output "storage_integration_iam_user" {
  description = "Snowflake-generated IAM user ARN to place in the trust policy"
  value       = snowflake_storage_integration.s3_stage.storage_aws_iam_user_arn
}

output "storage_integration_external_id" {
  description = "Snowflake-generated external ID to place in the trust policy"
  value       = snowflake_storage_integration.s3_stage.storage_aws_external_id
}
