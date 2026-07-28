# Secure Snowflake Data Platform & Governance Automation

[![CI](https://img.shields.io/badge/CI-GitHub%20Actions-2088FF?logo=githubactions&logoColor=white)](.github/workflows/ci.yml)
[![Terraform](https://img.shields.io/badge/IaC-Terraform-7B42BC?logo=terraform&logoColor=white)](terraform/)
[![Snowflake](https://img.shields.io/badge/Data%20Cloud-Snowflake-29B5E8?logo=snowflake&logoColor=white)](https://www.snowflake.com/)
[![dbt](https://img.shields.io/badge/Transform-dbt-FF694B?logo=dbt&logoColor=white)](dbt/)
[![Python](https://img.shields.io/badge/Python-3.11-3776AB?logo=python&logoColor=white)](ingestion/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

> **Enterprise-grade, governance-first data platform on the Snowflake Data Cloud.**
> Infrastructure-as-code provisions a secure medallion warehouse; a Python
> ingestion pipeline enforces data-quality gates; dbt builds business-ready
> marts; and governance-as-code applies RBAC, dynamic data masking, row-level
> security, and FinOps cost controls — all validated in a shift-left CI/CD
> pipeline.

Built to demonstrate **Cloud / DevOps + Data Platform Engineering** skills for
data-cloud-first organizations (Snowflake and similar), spanning secure
infrastructure, governance automation, and cost optimization.

---

## Business Value

| Outcome | Impact |
|---|---|
| **Governance-as-code** | PII masking, row-level security, and RBAC version-controlled and applied automatically — audit-ready for SOC 2 / GDPR / CCPA. |
| **Shift-left data quality** | Blocking quality gates stop dirty data from ever reaching the RAW layer, protecting every downstream mart. |
| **FinOps cost control** | Auto-suspend warehouses, hard credit resource monitors, and an anomaly-detecting cost monitor curb runaway spend. |
| **Reproducible environments** | One `make deploy ENV=prod` stands up an identical, secure platform in any account. |

---

## Architecture

```
                          SOURCE SYSTEMS
                                |
                                v
                 +------------------------------+
                 |   S3 External Stage (KMS)    |  <-- versioned, encrypted,
                 +------------------------------+      public access blocked
                                |  COPY INTO (storage integration + IAM role)
                                v
   BRONZE  +----------------------------------------------+
   (raw)   |  RAW_<env>.INGEST                             |  <-- Python ingestion
           |    - data-quality gate (blocking checks)     |      pipeline + tests
           +----------------------------------------------+
                                |  dbt (views)
                                v
   SILVER  +----------------------------------------------+
   (clean) |  STAGING_<env>.CORE                           |  <-- dedupe, conform,
           |    - stg_customer_transactions               |      type-cast
           +----------------------------------------------+
                                |  dbt (tables)
                                v
   GOLD    +----------------------------------------------+
   (marts) |  ANALYTICS_<env>.MARTS                        |  <-- business-ready
           |    - fct_daily_revenue                        |      + masking / RLS
           +----------------------------------------------+
                                |
                                v
                        BI / ANALYTICS ROLES
                    (governed by RBAC + policies)

   GOVERNANCE (cross-cutting):  RBAC hierarchy · dynamic data masking ·
   row access policies · classification tags · resource monitors · audit views
```

See [`docs/architecture.md`](docs/architecture.md) for the full write-up.

---

## Tech Stack

| Layer | Technologies |
|---|---|
| **Data Cloud** | Snowflake (databases, warehouses, RBAC, masking, row access policies, tags, resource monitors) |
| **Infrastructure as Code** | Terraform (Snowflake provider + AWS provider), S3 + DynamoDB remote state |
| **Cloud** | AWS S3 (external stage), IAM (storage integration, least privilege), KMS |
| **Ingestion** | Python 3.11, snowflake-connector-python, containerized (hardened multi-stage Docker) |
| **Transformation** | dbt (medallion models, tests, governance macros) |
| **CI/CD & Security** | GitHub Actions + Jenkins, Bandit (SAST), Checkov (IaC scan), Gitleaks (secrets), ruff, pytest |
| **FinOps / Ops** | Cost & anomaly monitor, query-performance diagnostics, Slack alerting |

---

## Repository Layout

```
snowflake-secure-data-platform/
├── terraform/          # IaC: databases, warehouses, RBAC, governance, S3 stage, IAM
├── ingestion/          # Python ingestion pipeline + data-quality gate + tests + Dockerfile
├── dbt/                # Medallion transformations (staging + marts), tests, macros
├── governance/         # SQL: RBAC, masking, row access, tags, audit queries
├── monitoring/         # FinOps cost monitor + query-performance diagnostics
├── scripts/            # deploy / dbt / governance-validation / Slack helpers
├── .github/workflows/  # CI/CD pipeline (shift-left security & quality)
├── Jenkinsfile         # Equivalent declarative Jenkins pipeline
├── Makefile            # Developer convenience targets
└── docs/               # Architecture, governance model, runbook, business impact
```

---

## Quickstart (local)

Run the data-quality gate against the bundled sample data — **no Snowflake
account required**:

```bash
make install
make ingest-dryrun     # runs blocking quality checks on sample_data/
make quality           # ruff + bandit + pytest (unit tests)
```

Validate the infrastructure code:

```bash
make tf-fmt tf-validate   # terraform fmt + validate
make checkov              # IaC security scan
```

Deploy the full platform to an environment (requires Snowflake + AWS creds via
env vars):

```bash
make deploy ENV=dev
```

Credentials are supplied **only** through environment variables / a secrets
manager (see [`dbt/profiles.yml.example`](dbt/profiles.yml.example)). Nothing
sensitive is ever committed.

---

## Security & Governance Controls

| Control | Where | Purpose |
|---|---|---|
| Functional / access **RBAC hierarchy** | `terraform/snowflake_rbac.tf`, `governance/rbac_setup.sql` | Least-privilege access at scale |
| **Dynamic data masking** | `terraform/snowflake_governance.tf`, `governance/masking_policies.sql` | PII protection by role |
| **Row access policies** | `governance/row_access_policies.sql` | Data residency / regional isolation |
| **Classification tags** | `governance/tags.sql` | Auto-discovery + tag-based masking |
| **Network policy** | `terraform/main.tf` | Restrict access to approved CIDRs |
| **Resource monitors** | `terraform/main.tf` | Hard credit ceilings (cost guardrail) |
| **Encrypted, private S3 stage** | `terraform/aws_s3_stage.tf` | KMS-encrypted, public access blocked |
| **Least-privilege IAM** | `terraform/aws_iam.tf` | Scoped storage-integration role |
| **Shift-left scanning** | `.github/workflows/ci.yml`, `Jenkinsfile` | Bandit + Checkov + Gitleaks on every PR |

Details in [`docs/security-gates.md`](docs/security-gates.md) and
[`docs/governance-model.md`](docs/governance-model.md).

---

## Documentation

- [Architecture](docs/architecture.md)
- [Governance Model](docs/governance-model.md)
- [Operational Runbook](docs/runbook.md)
- [Business Impact & ROI](docs/business-impact.md)

---

## Author

**Christian Gallon** — Cloud Security & Data Platform Engineer
_AWS · Snowflake · Terraform · dbt · Python · Governance & Least Privilege_
