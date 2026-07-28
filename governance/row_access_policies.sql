/******************************************************************************
 * row_access_policies.sql
 * Row-level security enforcing data residency / regional isolation. Users only
 * see rows for regions their role is mapped to (via ROLE_REGION_MAP).
 *****************************************************************************/

USE ROLE SYSADMIN;
USE DATABASE ANALYTICS_DEV;
USE SCHEMA GOVERNANCE;

-- Mapping table: which role can see which region
CREATE TABLE IF NOT EXISTS ROLE_REGION_MAP (
    role_name       STRING NOT NULL,
    allowed_region  STRING NOT NULL
);

-- Seed example mappings
MERGE INTO ROLE_REGION_MAP t
USING (
    SELECT 'FR_DATA_ANALYST' AS role_name, 'US' AS allowed_region
    UNION ALL SELECT 'FR_DATA_ANALYST', 'EU'
    UNION ALL SELECT 'FR_DATA_ENGINEER', 'US'
    UNION ALL SELECT 'FR_DATA_ENGINEER', 'EU'
    UNION ALL SELECT 'FR_DATA_ENGINEER', 'APAC'
    UNION ALL SELECT 'FR_DATA_ENGINEER', 'LATAM'
) s
ON t.role_name = s.role_name AND t.allowed_region = s.allowed_region
WHEN NOT MATCHED THEN INSERT (role_name, allowed_region) VALUES (s.role_name, s.allowed_region);

-- Row access policy referencing the mapping table
CREATE ROW ACCESS POLICY IF NOT EXISTS REGION_ISOLATION
AS (region STRING) RETURNS BOOLEAN ->
    CURRENT_ROLE() = 'FR_DATA_STEWARD'
    OR EXISTS (
        SELECT 1 FROM ANALYTICS_DEV.GOVERNANCE.ROLE_REGION_MAP m
        WHERE m.role_name = CURRENT_ROLE()
          AND m.allowed_region = region
    );

-- Attach the policy to a table's region column
-- ALTER TABLE ANALYTICS_DEV.MARTS.FCT_DAILY_REVENUE
--   ADD ROW ACCESS POLICY REGION_ISOLATION ON (region);
