# Operational Runbook

## Prerequisites

- Terraform >= 1.5, Python 3.11, dbt-snowflake 1.8.x, SnowSQL (optional).
- A Snowflake account with a service user configured for **key-pair (JWT)** auth.
- AWS account with permissions to create S3, KMS, and IAM resources.

## Environment Variables

| Variable | Purpose |
|---|---|
| `SNOWFLAKE_ACCOUNT` | Account identifier |
| `SNOWFLAKE_USER` | Service user |
| `SNOWFLAKE_PRIVATE_KEY_PATH` | Path to the PKCS#8 private key (`.p8`) |
| `SNOWFLAKE_PRIVATE_KEY_PASSPHRASE` | (optional) key passphrase |
| `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` | AWS creds for Terraform |
| `SLACK_WEBHOOK_URL` | (optional) pipeline alerts |
| `SNOWFLAKE_CREDIT_PRICE_USD` | $/credit for cost reporting (default 3.00) |

## First-Time Setup

1. **Bootstrap remote state** (one time): create the S3 state bucket and
   DynamoDB lock table referenced in `terraform/backend.tf`.
2. `cd terraform && terraform init && terraform apply -var environment=dev`.
   - The first apply creates the Snowflake storage integration.
3. Read the integration's IAM user + external ID:
   ```bash
   terraform output storage_integration_iam_user
   terraform output storage_integration_external_id
   ```
4. Re-apply with those values wired into the trust policy:
   ```bash
   terraform apply -var environment=dev \
     -var "snowflake_iam_user_arn=<arn>" \
     -var "snowflake_external_id=<id>"
   ```
5. Apply governance SQL and run dbt: `make deploy ENV=dev`.

## Routine Operations

| Task | Command |
|---|---|
| Ingest data (dry run) | `make ingest-dryrun` |
| Build + test dbt models | `make dbt-build ENV=dev` |
| Cost report | `python monitoring/cost_monitor.py` |
| Governance gate | `scripts/validate_governance.sh` |
| Full deploy | `make deploy ENV=prod` |

## Common Incidents

**Ingestion fails at the quality gate.** Inspect the printed Data Quality
Report; blocking failures (null keys, duplicates, out-of-range amounts) must be
fixed at source or via a source-system correction. The RAW layer is protected
by design — do not bypass the gate.

**Warehouse suspended by resource monitor.** The monthly credit ceiling was
hit. Review `monitoring/query_performance.sql` for expensive/ spilling queries,
right-size the warehouse, then raise the monitor quota if justified.

**Cost anomaly alert.** `cost_monitor.py --fail-on-anomaly` flagged a warehouse
exceeding 2x its 30-day baseline. Check for runaway BI usage, a missing
`auto_suspend`, or an unbounded backfill.

**PII masking gap.** `validate_governance.sh` failed — a `RESTRICTED_PII`
column has no masking policy. Attach the appropriate policy (see
`governance/masking_policies.sql`) and re-run.
