###############################################################################
# aws_s3_stage.tf
# S3 bucket used as an external stage for loading data into Snowflake.
# Hardened with encryption, versioning, public-access blocking, and a
# lifecycle policy. Snowflake reads via a storage integration (see aws_iam.tf).
###############################################################################

resource "aws_s3_bucket" "stage" {
  bucket = "${var.s3_stage_bucket_name}-${var.environment}"
}

resource "aws_s3_bucket_versioning" "stage" {
  bucket = aws_s3_bucket.stage.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "stage" {
  bucket = aws_s3_bucket.stage.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.stage.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "stage" {
  bucket                  = aws_s3_bucket.stage.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "stage" {
  bucket = aws_s3_bucket.stage.id

  rule {
    id     = "expire-raw-staged-files"
    status = "Enabled"
    filter {
      prefix = "raw/"
    }
    expiration {
      days = 30
    }
    noncurrent_version_expiration {
      noncurrent_days = 14
    }
  }
}

# KMS key for encrypting staged data at rest
resource "aws_kms_key" "stage" {
  description             = "KMS key for Snowflake S3 external stage encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true
}

resource "aws_kms_alias" "stage" {
  name          = "alias/snowflake-stage-${var.environment}"
  target_key_id = aws_kms_key.stage.key_id
}
