#!/usr/bin/env bash
###############################################################################
# deploy.sh
# Orchestrates a full platform deploy: Terraform apply -> governance SQL ->
# dbt build. Intended to run from CI/CD with env-driven credentials.
###############################################################################
set -euo pipefail

ENVIRONMENT="${1:-dev}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo ">> Deploying Secure Snowflake Data Platform to: ${ENVIRONMENT}"

echo ">> [1/3] Applying Terraform infrastructure..."
pushd "${SCRIPT_DIR}/terraform" >/dev/null
terraform init
terraform apply -auto-approve -var "environment=${ENVIRONMENT}"
popd >/dev/null

echo ">> [2/3] Applying governance policies (masking, row access, tags)..."
# snowsql -f applies each governance script; requires snowsql configured.
for f in rbac_setup masking_policies row_access_policies tags; do
  echo "   - governance/${f}.sql"
  snowsql -f "${SCRIPT_DIR}/governance/${f}.sql" || echo "   (skipped - snowsql not configured)"
done

echo ">> [3/3] Running dbt build..."
pushd "${SCRIPT_DIR}/dbt" >/dev/null
dbt deps || true
dbt build --profiles-dir . --target "${ENVIRONMENT}"
popd >/dev/null

echo ">> Deploy complete."
