###############################################################################
# variables.tf
# Input variables for the Secure Snowflake Data Platform infrastructure.
###############################################################################

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
}

variable "aws_region" {
  description = "AWS region for S3 staging and IAM resources"
  type        = string
  default     = "us-east-1"
}

variable "snowflake_account" {
  description = "Snowflake account identifier"
  type        = string
  sensitive   = true
}

variable "snowflake_organization" {
  description = "Snowflake organization name"
  type        = string
  sensitive   = true
}

variable "snowflake_user" {
  description = "Snowflake service user for Terraform automation"
  type        = string
  sensitive   = true
}

variable "warehouse_sizes" {
  description = "Warehouse T-shirt sizes per workload tier"
  type        = map(string)
  default = {
    ingestion = "SMALL"
    transform = "MEDIUM"
    analytics = "LARGE"
    adhoc     = "XSMALL"
  }
}

variable "auto_suspend_seconds" {
  description = "Seconds of inactivity before a warehouse auto-suspends (cost control)"
  type        = number
  default     = 60
}

variable "data_retention_days" {
  description = "Time Travel data retention window in days"
  type        = number
  default     = 7
}

variable "s3_stage_bucket_name" {
  description = "Name of the S3 bucket used as an external stage for Snowflake"
  type        = string
  default     = "snowflake-secure-platform-stage"
}

variable "allowed_ip_ranges" {
  description = "CIDR ranges permitted to access Snowflake via network policy"
  type        = list(string)
  default     = ["10.0.0.0/8"]
}

variable "snowflake_iam_user_arn" {
  description = "Snowflake-provided IAM user ARN for the storage integration trust policy. Populated on the second apply after the storage integration is created."
  type        = string
  default     = "arn:aws:iam::000000000000:user/placeholder-set-after-integration"
}

variable "snowflake_external_id" {
  description = "Snowflake-provided external ID for the storage integration trust policy. Populated on the second apply."
  type        = string
  default     = "PLACEHOLDER_EXTERNAL_ID"
}
