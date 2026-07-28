/******************************************************************************
 * query_performance.sql
 * Performance & optimization diagnostics from ACCOUNT_USAGE.QUERY_HISTORY.
 * Surface expensive queries, spilling, and poor pruning for tuning.
 *****************************************************************************/

-- 1. Top 20 longest-running queries in the last 7 days
SELECT query_id,
       user_name,
       warehouse_name,
       ROUND(total_elapsed_time / 1000, 1) AS elapsed_sec,
       ROUND(bytes_scanned / POWER(1024, 3), 2) AS gb_scanned,
       query_text
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE start_time > DATEADD('day', -7, CURRENT_TIMESTAMP())
  AND execution_status = 'SUCCESS'
ORDER BY total_elapsed_time DESC
LIMIT 20;

-- 2. Queries spilling to local/remote disk (undersized warehouse signal)
SELECT query_id,
       warehouse_name,
       bytes_spilled_to_local_storage,
       bytes_spilled_to_remote_storage
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE start_time > DATEADD('day', -7, CURRENT_TIMESTAMP())
  AND (bytes_spilled_to_local_storage > 0 OR bytes_spilled_to_remote_storage > 0)
ORDER BY bytes_spilled_to_remote_storage DESC
LIMIT 20;

-- 3. Poorly-pruned scans (scanned >> returned - candidates for clustering)
SELECT query_id,
       warehouse_name,
       partitions_scanned,
       partitions_total,
       ROUND(100 * partitions_scanned / NULLIF(partitions_total, 0), 1) AS pct_scanned
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE start_time > DATEADD('day', -7, CURRENT_TIMESTAMP())
  AND partitions_total > 100
  AND partitions_scanned / NULLIF(partitions_total, 0) > 0.8
ORDER BY partitions_scanned DESC
LIMIT 20;
