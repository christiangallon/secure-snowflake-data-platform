# Architecture

## Overview

The Secure Snowflake Data Platform implements a **medallion (bronze / silver /
gold) architecture** on the Snowflake Data Cloud, provisioned entirely through
Terraform and governed by policy-as-code. Data flows from source systems into
an encrypted S3 external stage, is loaded into the RAW layer behind a
data-quality gate, refined by dbt into conformed staging models, and finally
published as business-ready marts protected by masking and row-level security.

## Layers

### Ingest (S3 External Stage)
- KMS-encrypted, versioned S3 bucket with all public access blocked.
- Snowflake reads via a **storage integration** that assumes a least-privilege
  IAM role (external ID + scoped bucket ARN) — no long-lived AWS keys.
- Lifecycle rules expire raw staged files after 30 days.

### Bronze — `RAW_<env>.INGEST`
- Landing zone for raw, untransformed source data.
- The Python ingestion pipeline runs a **blocking data-quality gate** before
  `COPY INTO`. Failing rows abort the load so bad data never lands.

### Silver — `STAGING_<env>.CORE`
- dbt **views** that clean, type-cast, and deduplicate raw data
  (`stg_customer_transactions`), keeping the latest record per key.

### Gold — `ANALYTICS_<env>.MARTS`
- dbt **tables** that aggregate conformed data into business-ready marts
  (`fct_daily_revenue`).
- Sensitive columns carry masking policies; region-scoped tables carry row
  access policies.

## Compute & Cost

Workload-isolated warehouses (ingestion / transform / analytics) each
auto-suspend after 60s of inactivity and auto-resume on demand. The analytics
warehouse scales to a multi-cluster configuration in production for BI
concurrency. A monthly **resource monitor** enforces a hard credit ceiling with
notify/suspend triggers.

## Security & Governance (cross-cutting)

- **RBAC**: functional roles (what a person does) are granted access roles
  (what an object exposes), following Snowflake's recommended pattern.
- **Dynamic data masking**: PII (e.g. email) is masked for all but stewards.
- **Row access policies**: enforce data residency by mapping roles to regions.
- **Tags**: classify columns (`PUBLIC` → `RESTRICTED_PII`) to drive tag-based
  masking and automated sensitive-data discovery.
- **Network policy**: restricts account access to approved corporate CIDRs.

## CI/CD

Every pull request runs a shift-left pipeline: ruff lint, Bandit SAST, pytest,
Gitleaks secret scan, `terraform fmt`/`validate`, and Checkov IaC scanning.
Merges to `main` compile dbt and (optionally) apply infrastructure with a
manual approval gate for production.

## Data Flow Summary

```
Source -> S3 (KMS) -> RAW (quality gate) -> STAGING (dbt views)
       -> ANALYTICS (dbt tables + masking + RLS) -> BI roles
```
