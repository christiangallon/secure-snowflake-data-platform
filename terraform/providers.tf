###############################################################################
# providers.tf
# Provider configuration for the Secure Snowflake Data Platform.
# Uses the official Snowflake and AWS providers. Credentials are supplied via
# environment variables (SNOWFLAKE_*, AWS_*) or a secrets manager - never
# hardcoded in source control.
###############################################################################

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    snowflake = {
      source  = "Snowflake-Labs/snowflake"
      version = "~> 0.94"
    }
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.40"
    }
  }
}

# Snowflake provider - authenticates using key-pair auth (recommended for CI/CD)
# Set via env: SNOWFLAKE_ACCOUNT, SNOWFLAKE_USER, SNOWFLAKE_PRIVATE_KEY_PATH
provider "snowflake" {
  account_name      = var.snowflake_account
  organization_name = var.snowflake_organization
  user              = var.snowflake_user
  role              = "SECURITYADMIN"
  authenticator     = "SNOWFLAKE_JWT"
}

# Second Snowflake provider aliased to SYSADMIN for object creation
provider "snowflake" {
  alias             = "sysadmin"
  account_name      = var.snowflake_account
  organization_name = var.snowflake_organization
  user              = var.snowflake_user
  role              = "SYSADMIN"
  authenticator     = "SNOWFLAKE_JWT"
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "snowflake-secure-data-platform"
      Environment = var.environment
      ManagedBy   = "Terraform"
      Owner       = "DataPlatformEngineering"
    }
  }
}
