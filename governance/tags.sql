/******************************************************************************
 * tags.sql
 * Object tagging for data classification and cost attribution. Tags drive
 * tag-based masking, automated discovery of sensitive data, and chargeback.
 *****************************************************************************/

USE ROLE SYSADMIN;
USE DATABASE ANALYTICS_DEV;
USE SCHEMA GOVERNANCE;

CREATE TAG IF NOT EXISTS DATA_CLASSIFICATION
    ALLOWED_VALUES 'PUBLIC', 'INTERNAL', 'CONFIDENTIAL', 'RESTRICTED_PII'
    COMMENT = 'Sensitivity classification for columns and tables';

CREATE TAG IF NOT EXISTS COST_CENTER
    COMMENT = 'Cost center attribution for chargeback reporting';

-- Classify sensitive columns
-- ALTER TABLE ANALYTICS_DEV.MARTS.DIM_CUSTOMER
--   MODIFY COLUMN customer_email SET TAG DATA_CLASSIFICATION = 'RESTRICTED_PII';

-- Tag-based masking: automatically mask any column tagged RESTRICTED_PII
-- ALTER TAG DATA_CLASSIFICATION SET MASKING POLICY PII_FULL_MASK;

-- Discover all columns carrying a given classification (governance audit)
-- SELECT *
-- FROM SNOWFLAKE.ACCOUNT_USAGE.TAG_REFERENCES
-- WHERE TAG_NAME = 'DATA_CLASSIFICATION'
--   AND TAG_VALUE = 'RESTRICTED_PII';
