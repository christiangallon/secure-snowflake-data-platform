###############################################################################
# backend.tf
# Remote state backend. State is stored in an encrypted S3 bucket with a
# DynamoDB table for state locking to prevent concurrent applies.
# Bootstrap the bucket/table once before running `terraform init`.
###############################################################################

terraform {
  backend "s3" {
    bucket         = "snowflake-secure-platform-tfstate"
    key            = "data-platform/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "snowflake-secure-platform-tflock"
    encrypt        = true
  }
}
