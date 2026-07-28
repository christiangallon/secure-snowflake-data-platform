###############################################################################
# snowflake_governance.tf
# Data governance controls: dynamic data masking, row access policies,
# object tagging, and tag-based classification. These enforce PII protection
# and compliance (SOC 2 / GDPR / CCPA) directly in the data layer.
###############################################################################

# ----------------------------------------------------------------------------
# Governance schema to hold policies and tags
# ----------------------------------------------------------------------------
resource "snowflake_schema" "governance" {
  provider = snowflake.sysadmin
  database = snowflake_database.analytics.name
  name     = "GOVERNANCE"
  comment  = "Central store for masking policies, row access policies, and tags"
}

# ----------------------------------------------------------------------------
# Classification tags
# ----------------------------------------------------------------------------
resource "snowflake_tag" "data_classification" {
  provider       = snowflake.sysadmin
  name           = "DATA_CLASSIFICATION"
  database       = snowflake_database.analytics.name
  schema         = snowflake_schema.governance.name
  allowed_values = ["PUBLIC", "INTERNAL", "CONFIDENTIAL", "RESTRICTED_PII"]
  comment        = "Sensitivity classification applied to columns and tables"
}

resource "snowflake_tag" "cost_center" {
  provider = snowflake.sysadmin
  name     = "COST_CENTER"
  database = snowflake_database.analytics.name
  schema   = snowflake_schema.governance.name
  comment  = "Cost center attribution for chargeback reporting"
}

# ----------------------------------------------------------------------------
# Dynamic data masking policy for email (PII)
# Only data stewards see cleartext; everyone else sees a masked value.
# ----------------------------------------------------------------------------
resource "snowflake_masking_policy" "email_mask" {
  provider = snowflake.sysadmin
  name     = "EMAIL_MASK"
  database = snowflake_database.analytics.name
  schema   = snowflake_schema.governance.name

  argument {
    name = "val"
    type = "STRING"
  }
  return_data_type = "STRING"

  body = <<-SQL
    CASE
      WHEN CURRENT_ROLE() IN ('FR_DATA_STEWARD', 'ACCOUNTADMIN')
        THEN val
      ELSE REGEXP_REPLACE(val, '^[^@]+', '****')
    END
  SQL

  comment = "Masks the local part of email addresses for non-privileged roles"
}

# Masking policy for national identifiers / SSN-like fields
resource "snowflake_masking_policy" "pii_full_mask" {
  provider = snowflake.sysadmin
  name     = "PII_FULL_MASK"
  database = snowflake_database.analytics.name
  schema   = snowflake_schema.governance.name

  argument {
    name = "val"
    type = "STRING"
  }
  return_data_type = "STRING"

  body = <<-SQL
    CASE
      WHEN CURRENT_ROLE() IN ('FR_DATA_STEWARD', 'ACCOUNTADMIN')
        THEN val
      ELSE '***REDACTED***'
    END
  SQL

  comment = "Fully redacts restricted PII for non-privileged roles"
}

# ----------------------------------------------------------------------------
# Row access policy - regional data isolation (data residency)
# ----------------------------------------------------------------------------
resource "snowflake_row_access_policy" "region_isolation" {
  provider = snowflake.sysadmin
  name     = "REGION_ISOLATION"
  database = snowflake_database.analytics.name
  schema   = snowflake_schema.governance.name

  argument {
    name = "region"
    type = "VARCHAR"
  }

  body = <<-SQL
    CURRENT_ROLE() = 'FR_DATA_STEWARD'
    OR EXISTS (
      SELECT 1
      FROM ANALYTICS_${upper(var.environment)}.GOVERNANCE.ROLE_REGION_MAP m
      WHERE m.role_name = CURRENT_ROLE()
        AND m.allowed_region = region
    )
  SQL

  comment = "Restricts row visibility to a user's authorized data region"
}
