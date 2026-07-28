#!/usr/bin/env bash
###############################################################################
# run_dbt.sh - convenience wrapper to run the dbt build with tests.
###############################################################################
set -euo pipefail

TARGET="${1:-dev}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

pushd "${SCRIPT_DIR}/dbt" >/dev/null
dbt deps || true
dbt build --profiles-dir . --target "${TARGET}"
dbt test --profiles-dir . --target "${TARGET}"
popd >/dev/null
