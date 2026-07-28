/******************************************************************************
 * masking_policies.sql
 * Dynamic data masking policies for PII protection. Non-privileged roles see
 * masked values; only FR_DATA_STEWARD / ACCOUNTADMIN see cleartext.
 * Managed in code via Terraform (snowflake_governance.tf); documented here.
 *****************************************************************************/

USE ROLE SYSADMIN;
USE DATABASE ANALYTICS_DEV;
USE SCHEMA GOVERNANCE;

-- Partial mask for email: keep domain, hide local part
CREATE MASKING POLICY IF NOT EXISTS EMAIL_MASK AS (val STRING) RETURNS STRING ->
  CASE
    WHEN CURRENT_ROLE() IN ('FR_DATA_STEWARD', 'ACCOUNTADMIN') THEN val
    ELSE REGEXP_REPLACE(val, '^[^@]+', '****')
  END;

-- Full redaction for restricted PII (SSN, national IDs, etc.)
CREATE MASKING POLICY IF NOT EXISTS PII_FULL_MASK AS (val STRING) RETURNS STRING ->
  CASE
    WHEN CURRENT_ROLE() IN ('FR_DATA_STEWARD', 'ACCOUNTADMIN') THEN val
    ELSE '***REDACTED***'
  END;

-- Numeric masking for financial amounts (round to nearest 100 for analysts)
CREATE MASKING POLICY IF NOT EXISTS AMOUNT_FUZZ AS (val NUMBER) RETURNS NUMBER ->
  CASE
    WHEN CURRENT_ROLE() IN ('FR_DATA_STEWARD', 'FR_DATA_ENGINEER', 'ACCOUNTADMIN') THEN val
    ELSE ROUND(val, -2)
  END;

-- Attach a policy to a column
-- ALTER TABLE ANALYTICS_DEV.MARTS.DIM_CUSTOMER
--   MODIFY COLUMN customer_email SET MASKING POLICY EMAIL_MASK;
