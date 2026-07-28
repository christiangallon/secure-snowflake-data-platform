/******************************************************************************
 * audit_queries.sql
 * Security & compliance audit queries against SNOWFLAKE.ACCOUNT_USAGE.
 * Run periodically (or via the monitoring job) to evidence SOC 2 / access
 * governance controls.
 *****************************************************************************/

-- 1. Users who have not logged in for 90+ days (deprovisioning candidates)
SELECT name, last_success_login, disabled
FROM SNOWFLAKE.ACCOUNT_USAGE.USERS
WHERE (last_success_login < DATEADD('day', -90, CURRENT_TIMESTAMP())
       OR last_success_login IS NULL)
  AND deleted_on IS NULL
ORDER BY last_success_login NULLS FIRST;

-- 2. Roles granted directly to users (should prefer functional roles)
SELECT grantee_name AS user_name, role AS granted_role, granted_on
FROM SNOWFLAKE.ACCOUNT_USAGE.GRANTS_TO_USERS
WHERE deleted_on IS NULL
ORDER BY grantee_name;

-- 3. Failed login attempts in the last 7 days (brute-force detection)
SELECT user_name, client_ip, error_message, COUNT(*) AS attempts
FROM SNOWFLAKE.ACCOUNT_USAGE.LOGIN_HISTORY
WHERE is_success = 'NO'
  AND event_timestamp > DATEADD('day', -7, CURRENT_TIMESTAMP())
GROUP BY user_name, client_ip, error_message
ORDER BY attempts DESC;

-- 4. Columns with sensitive classification that are NOT masked (gap analysis)
SELECT ref.object_database, ref.object_schema, ref.object_name, ref.column_name
FROM SNOWFLAKE.ACCOUNT_USAGE.TAG_REFERENCES ref
LEFT JOIN SNOWFLAKE.ACCOUNT_USAGE.POLICY_REFERENCES pol
  ON ref.object_name = pol.ref_entity_name
 AND ref.column_name = pol.ref_column_name
 AND pol.policy_kind = 'MASKING_POLICY'
WHERE ref.tag_name = 'DATA_CLASSIFICATION'
  AND ref.tag_value = 'RESTRICTED_PII'
  AND pol.policy_name IS NULL;

-- 5. Warehouse credit consumption by warehouse (cost governance)
SELECT warehouse_name,
       SUM(credits_used) AS total_credits,
       SUM(credits_used) * 3.00 AS est_cost_usd  -- adjust $/credit to contract
FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
WHERE start_time > DATEADD('day', -30, CURRENT_TIMESTAMP())
GROUP BY warehouse_name
ORDER BY total_credits DESC;
