###############################################################################
# main.tf
# Core Snowflake account objects: databases, schemas, and warehouses.
# Implements a medallion (bronze/silver/gold) data architecture with
# workload-isolated, auto-suspending warehouses for cost governance.
###############################################################################

# ----------------------------------------------------------------------------
# Databases - one per medallion layer for clear separation of concerns
# ----------------------------------------------------------------------------
resource "snowflake_database" "raw" {
  provider                    = snowflake.sysadmin
  name                        = "RAW_${upper(var.environment)}"
  comment                     = "Bronze layer - raw ingested data, no transformations"
  data_retention_time_in_days = var.data_retention_days
}

resource "snowflake_database" "staging" {
  provider                    = snowflake.sysadmin
  name                        = "STAGING_${upper(var.environment)}"
  comment                     = "Silver layer - cleaned, conformed, deduplicated data"
  data_retention_time_in_days = var.data_retention_days
}

resource "snowflake_database" "analytics" {
  provider                    = snowflake.sysadmin
  name                        = "ANALYTICS_${upper(var.environment)}"
  comment                     = "Gold layer - business-ready marts and aggregates"
  data_retention_time_in_days = var.data_retention_days
}

# ----------------------------------------------------------------------------
# Schemas
# ----------------------------------------------------------------------------
resource "snowflake_schema" "raw_ingest" {
  provider = snowflake.sysadmin
  database = snowflake_database.raw.name
  name     = "INGEST"
  comment  = "Landing zone for raw source data"
}

resource "snowflake_schema" "staging_core" {
  provider = snowflake.sysadmin
  database = snowflake_database.staging.name
  name     = "CORE"
  comment  = "Conformed core entities"
}

resource "snowflake_schema" "analytics_marts" {
  provider = snowflake.sysadmin
  database = snowflake_database.analytics.name
  name     = "MARTS"
  comment  = "Business-facing data marts"
}

# ----------------------------------------------------------------------------
# Warehouses - workload isolated with aggressive auto-suspend for cost control
# ----------------------------------------------------------------------------
resource "snowflake_warehouse" "ingestion" {
  provider            = snowflake.sysadmin
  name                = "WH_INGESTION_${upper(var.environment)}"
  warehouse_size      = var.warehouse_sizes["ingestion"]
  auto_suspend        = var.auto_suspend_seconds
  auto_resume         = true
  initially_suspended = true
  comment             = "Dedicated warehouse for ingestion workloads"
}

resource "snowflake_warehouse" "transform" {
  provider            = snowflake.sysadmin
  name                = "WH_TRANSFORM_${upper(var.environment)}"
  warehouse_size      = var.warehouse_sizes["transform"]
  auto_suspend        = var.auto_suspend_seconds
  auto_resume         = true
  initially_suspended = true
  comment             = "Dedicated warehouse for dbt transformations"
}

resource "snowflake_warehouse" "analytics" {
  provider            = snowflake.sysadmin
  name                = "WH_ANALYTICS_${upper(var.environment)}"
  warehouse_size      = var.warehouse_sizes["analytics"]
  auto_suspend        = var.auto_suspend_seconds
  auto_resume         = true
  initially_suspended = true
  comment             = "Dedicated warehouse for BI and analytics queries"

  # Multi-cluster scaling for concurrent BI users (prod only)
  max_cluster_count = var.environment == "prod" ? 3 : 1
  min_cluster_count = 1
  scaling_policy    = "STANDARD"
}

# ----------------------------------------------------------------------------
# Account-level network policy - restrict access to approved IP ranges
# ----------------------------------------------------------------------------
resource "snowflake_network_policy" "platform" {
  name            = "SECURE_PLATFORM_POLICY"
  allowed_ip_list = var.allowed_ip_ranges
  comment         = "Restricts Snowflake access to approved corporate CIDR ranges"
}

# ----------------------------------------------------------------------------
# Resource monitor - hard credit ceiling to prevent runaway spend
# ----------------------------------------------------------------------------
resource "snowflake_resource_monitor" "platform_budget" {
  name            = "PLATFORM_MONTHLY_BUDGET"
  credit_quota    = var.environment == "prod" ? 1000 : 100
  frequency       = "MONTHLY"
  start_timestamp = "IMMEDIATELY"

  notify_triggers           = [50, 75, 90]
  suspend_trigger           = 95
  suspend_immediate_trigger = 100
}
