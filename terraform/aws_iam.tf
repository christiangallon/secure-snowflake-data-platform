###############################################################################
# aws_iam.tf
# IAM role that Snowflake assumes (via a storage integration) to read/write
# the S3 external stage. Trust policy is scoped to the Snowflake-provided
# IAM user ARN and external ID for secure cross-account access.
###############################################################################

data "aws_caller_identity" "current" {}

# IAM policy granting least-privilege access to the stage bucket only
data "aws_iam_policy_document" "snowflake_stage_access" {
  statement {
    sid    = "StageBucketObjectAccess"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:GetObjectVersion",
      "s3:PutObject",
      "s3:DeleteObject"
    ]
    resources = ["${aws_s3_bucket.stage.arn}/*"]
  }

  statement {
    sid    = "StageBucketListAccess"
    effect = "Allow"
    actions = [
      "s3:ListBucket",
      "s3:GetBucketLocation"
    ]
    resources = [aws_s3_bucket.stage.arn]
  }

  statement {
    sid    = "KmsDecryptForStage"
    effect = "Allow"
    actions = [
      "kms:Decrypt",
      "kms:GenerateDataKey"
    ]
    resources = [aws_kms_key.stage.arn]
  }
}

resource "aws_iam_policy" "snowflake_stage_access" {
  name        = "snowflake-stage-access-${var.environment}"
  description = "Least-privilege access for Snowflake storage integration"
  policy      = data.aws_iam_policy_document.snowflake_stage_access.json
}

# Trust policy - Snowflake supplies the IAM user ARN + external ID AFTER the
# storage integration is created. These are wired in via variables on apply #2.
data "aws_iam_policy_document" "snowflake_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "AWS"
      identifiers = [var.snowflake_iam_user_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "sts:ExternalId"
      values   = [var.snowflake_external_id]
    }
  }
}

resource "aws_iam_role" "snowflake_stage" {
  name               = "snowflake-stage-role-${var.environment}"
  assume_role_policy = data.aws_iam_policy_document.snowflake_assume_role.json
}

resource "aws_iam_role_policy_attachment" "snowflake_stage" {
  role       = aws_iam_role.snowflake_stage.name
  policy_arn = aws_iam_policy.snowflake_stage_access.arn
}

# ----------------------------------------------------------------------------
# Snowflake-side storage integration referencing the IAM role above
# ----------------------------------------------------------------------------
resource "snowflake_storage_integration" "s3_stage" {
  provider                  = snowflake.sysadmin
  name                      = "S3_STAGE_INTEGRATION"
  type                      = "EXTERNAL_STAGE"
  enabled                   = true
  storage_provider          = "S3"
  storage_aws_role_arn      = aws_iam_role.snowflake_stage.arn
  storage_allowed_locations = ["s3://${aws_s3_bucket.stage.id}/"]
  comment                   = "Secure integration between Snowflake and the S3 external stage"
}
