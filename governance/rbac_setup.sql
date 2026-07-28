/******************************************************************************
 * rbac_setup.sql
 * Reference RBAC bootstrap illustrating the functional/access role pattern.
 * Terraform (snowflake_rbac.tf) manages this in code; this script documents
 * the equivalent SQL and can be used for manual audits or break-glass setup.
 *****************************************************************************/

USE ROLE SECURITYADMIN;

-- ---------------------------------------------------------------------------
-- Functional roles (assigned to people / groups)
-- ---------------------------------------------------------------------------
CREATE ROLE IF NOT EXISTS FR_DATA_ENGINEER  COMMENT = 'Data engineers - pipelines & transforms';
CREATE ROLE IF NOT EXISTS FR_DATA_ANALYST   COMMENT = 'Analysts - read gold layer';
CREATE ROLE IF NOT EXISTS FR_DATA_STEWARD   COMMENT = 'Governance - manages PII access';
CREATE ROLE IF NOT EXISTS FR_PIPELINE_SERVICE COMMENT = 'CI/CD service account role';

-- ---------------------------------------------------------------------------
-- Access roles (hold object privileges, granted TO functional roles)
-- ---------------------------------------------------------------------------
CREATE ROLE IF NOT EXISTS AR_RAW_READ;
CREATE ROLE IF NOT EXISTS AR_ANALYTICS_READ;
CREATE ROLE IF NOT EXISTS AR_TRANSFORM_RW;

-- Object grants to access roles (least privilege)
GRANT USAGE ON DATABASE ANALYTICS_DEV TO ROLE AR_ANALYTICS_READ;
GRANT USAGE ON SCHEMA ANALYTICS_DEV.MARTS TO ROLE AR_ANALYTICS_READ;
GRANT SELECT ON ALL TABLES IN SCHEMA ANALYTICS_DEV.MARTS TO ROLE AR_ANALYTICS_READ;
GRANT SELECT ON FUTURE TABLES IN SCHEMA ANALYTICS_DEV.MARTS TO ROLE AR_ANALYTICS_READ;

-- Role hierarchy: access roles roll up into functional roles
GRANT ROLE AR_ANALYTICS_READ TO ROLE FR_DATA_ANALYST;
GRANT ROLE AR_TRANSFORM_RW   TO ROLE FR_DATA_ENGINEER;
GRANT ROLE AR_TRANSFORM_RW   TO ROLE FR_PIPELINE_SERVICE;

-- Functional roles roll up to SYSADMIN for centralized management
GRANT ROLE FR_DATA_ENGINEER TO ROLE SYSADMIN;
GRANT ROLE FR_DATA_ANALYST  TO ROLE SYSADMIN;

-- Example: assign a functional role to a user
-- GRANT ROLE FR_DATA_ANALYST TO USER JANE_DOE;
