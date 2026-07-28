###############################################################################
# snowflake_rbac.tf
# Role-Based Access Control following the principle of least privilege.
# Implements a functional + access role hierarchy:
#   Functional roles (what a person does)  ->  Access roles (what an object grants)
# This is the Snowflake-recommended RBAC pattern for scalable governance.
###############################################################################

# ----------------------------------------------------------------------------
# Functional roles - assigned to users/groups
# ----------------------------------------------------------------------------
resource "snowflake_account_role" "data_engineer" {
  name    = "FR_DATA_ENGINEER"
  comment = "Functional role for data engineers - manages pipelines and transforms"
}

resource "snowflake_account_role" "data_analyst" {
  name    = "FR_DATA_ANALYST"
  comment = "Functional role for analysts - read access to gold layer"
}

resource "snowflake_account_role" "data_steward" {
  name    = "FR_DATA_STEWARD"
  comment = "Functional role for governance - manages tags, policies, and PII access"
}

resource "snowflake_account_role" "pipeline_service" {
  name    = "FR_PIPELINE_SERVICE"
  comment = "Service role used by CI/CD ingestion and dbt automation"
}

# ----------------------------------------------------------------------------
# Access roles - granted to functional roles, hold object privileges
# ----------------------------------------------------------------------------
resource "snowflake_account_role" "raw_read" {
  name    = "AR_RAW_READ"
  comment = "Read access to the raw (bronze) database"
}

resource "snowflake_account_role" "analytics_read" {
  name    = "AR_ANALYTICS_READ"
  comment = "Read access to the analytics (gold) database"
}

resource "snowflake_account_role" "transform_readwrite" {
  name    = "AR_TRANSFORM_RW"
  comment = "Read/write access across staging and analytics for transformations"
}

# ----------------------------------------------------------------------------
# Database-level grants to access roles
# ----------------------------------------------------------------------------
resource "snowflake_grant_privileges_to_account_role" "raw_read_usage" {
  account_role_name = snowflake_account_role.raw_read.name
  privileges        = ["USAGE"]
  on_account_object {
    object_type = "DATABASE"
    object_name = snowflake_database.raw.name
  }
}

resource "snowflake_grant_privileges_to_account_role" "analytics_read_usage" {
  account_role_name = snowflake_account_role.analytics_read.name
  privileges        = ["USAGE"]
  on_account_object {
    object_type = "DATABASE"
    object_name = snowflake_database.analytics.name
  }
}

resource "snowflake_grant_privileges_to_account_role" "analytics_read_schema" {
  account_role_name = snowflake_account_role.analytics_read.name
  privileges        = ["USAGE"]
  on_schema {
    schema_name = "\"${snowflake_database.analytics.name}\".\"${snowflake_schema.analytics_marts.name}\""
  }
}

# Future grants - automatically apply to newly created tables/views
resource "snowflake_grant_privileges_to_account_role" "analytics_future_select" {
  account_role_name = snowflake_account_role.analytics_read.name
  privileges        = ["SELECT"]
  on_schema_object {
    future {
      object_type_plural = "TABLES"
      in_schema          = "\"${snowflake_database.analytics.name}\".\"${snowflake_schema.analytics_marts.name}\""
    }
  }
}

# ----------------------------------------------------------------------------
# Role hierarchy - access roles roll up into functional roles
# ----------------------------------------------------------------------------
resource "snowflake_grant_account_role" "analyst_gets_analytics_read" {
  role_name        = snowflake_account_role.analytics_read.name
  parent_role_name = snowflake_account_role.data_analyst.name
}

resource "snowflake_grant_account_role" "engineer_gets_transform" {
  role_name        = snowflake_account_role.transform_readwrite.name
  parent_role_name = snowflake_account_role.data_engineer.name
}

resource "snowflake_grant_account_role" "service_gets_transform" {
  role_name        = snowflake_account_role.transform_readwrite.name
  parent_role_name = snowflake_account_role.pipeline_service.name
}

# All functional roles roll up to SYSADMIN for centralized management
resource "snowflake_grant_account_role" "engineer_to_sysadmin" {
  role_name        = snowflake_account_role.data_engineer.name
  parent_role_name = "SYSADMIN"
}

# ----------------------------------------------------------------------------
# Warehouse usage grants
# ----------------------------------------------------------------------------
resource "snowflake_grant_privileges_to_account_role" "service_wh_ingestion" {
  account_role_name = snowflake_account_role.pipeline_service.name
  privileges        = ["USAGE", "OPERATE"]
  on_account_object {
    object_type = "WAREHOUSE"
    object_name = snowflake_warehouse.ingestion.name
  }
}

resource "snowflake_grant_privileges_to_account_role" "engineer_wh_transform" {
  account_role_name = snowflake_account_role.data_engineer.name
  privileges        = ["USAGE", "OPERATE"]
  on_account_object {
    object_type = "WAREHOUSE"
    object_name = snowflake_warehouse.transform.name
  }
}

resource "snowflake_grant_privileges_to_account_role" "analyst_wh_analytics" {
  account_role_name = snowflake_account_role.data_analyst.name
  privileges        = ["USAGE"]
  on_account_object {
    object_type = "WAREHOUSE"
    object_name = snowflake_warehouse.analytics.name
  }
}
