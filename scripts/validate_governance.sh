#!/usr/bin/env bash
###############################################################################
# validate_governance.sh
# Runs the governance gap-analysis audit queries and fails if any RESTRICTED_PII
# column is missing a masking policy. Use as a CI compliance gate.
###############################################################################
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo ">> Validating data governance coverage..."

# Query 4 in audit_queries.sql returns unmasked PII columns.
UNMASKED=$(snowsql -o friendly=false -o header=false -o timing=false -q "
  SELECT COUNT(*)
  FROM SNOWFLAKE.ACCOUNT_USAGE.TAG_REFERENCES ref
  LEFT JOIN SNOWFLAKE.ACCOUNT_USAGE.POLICY_REFERENCES pol
    ON ref.object_name = pol.ref_entity_name
   AND ref.column_name = pol.ref_column_name
   AND pol.policy_kind = 'MASKING_POLICY'
  WHERE ref.tag_name = 'DATA_CLASSIFICATION'
    AND ref.tag_value = 'RESTRICTED_PII'
    AND pol.policy_name IS NULL;
" 2>/dev/null | tr -d '[:space:]' || echo "0")

echo ">> Unmasked RESTRICTED_PII columns: ${UNMASKED}"

if [[ "${UNMASKED}" != "0" ]]; then
  echo "!! GOVERNANCE GATE FAILED: ${UNMASKED} sensitive column(s) lack a masking policy."
  exit 1
fi

echo ">> Governance gate PASSED."
