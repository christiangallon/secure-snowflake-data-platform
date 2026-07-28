# Governance Model

Governance is treated as **code**: every access control, masking rule, and
classification is version-controlled and applied through automation, making the
platform continuously audit-ready.

## RBAC: Functional + Access Roles

Snowflake's recommended two-tier model separates *identity* from *privilege*:

```
USER ──granted──> FUNCTIONAL ROLE ──granted──> ACCESS ROLE ──holds──> OBJECT PRIVILEGES
                  (FR_DATA_ANALYST)            (AR_ANALYTICS_READ)     (SELECT on MARTS)
```

- **Functional roles** (`FR_DATA_ENGINEER`, `FR_DATA_ANALYST`,
  `FR_DATA_STEWARD`, `FR_PIPELINE_SERVICE`) map to what a person or service
  does.
- **Access roles** (`AR_RAW_READ`, `AR_ANALYTICS_READ`, `AR_TRANSFORM_RW`) hold
  object privileges and are granted *to* functional roles.
- Adding a new dataset means creating/adjusting an access role once — every
  functional role that should see it inherits automatically.

## Data Classification

| Tag value | Meaning | Default treatment |
|---|---|---|
| `PUBLIC` | Non-sensitive | No masking |
| `INTERNAL` | Internal business data | Access-controlled |
| `CONFIDENTIAL` | Sensitive business data | Restricted roles |
| `RESTRICTED_PII` | Personal data | Masked; steward-only cleartext |

Tag-based masking lets a single policy attach to *every* column carrying a tag,
so newly-added PII columns are protected automatically.

## Dynamic Data Masking

| Policy | Applies to | Non-privileged sees |
|---|---|---|
| `EMAIL_MASK` | Email columns | `****@domain.com` |
| `PII_FULL_MASK` | SSN / national IDs | `***REDACTED***` |
| `AMOUNT_FUZZ` | Financial amounts | Rounded to nearest 100 |

Only `FR_DATA_STEWARD` and `ACCOUNTADMIN` see cleartext.

## Row-Level Security

`REGION_ISOLATION` restricts each role to the data regions it is mapped to in
`ROLE_REGION_MAP`, enforcing data-residency requirements (e.g. EU analysts see
only EU rows). Stewards bypass for governance.

## Auditing

`governance/audit_queries.sql` provides ready-to-run compliance evidence:
- Dormant users (90+ days) for deprovisioning
- Roles granted directly to users (anti-pattern detection)
- Failed login attempts (brute-force signal)
- **Gap analysis**: `RESTRICTED_PII` columns missing a masking policy
- Warehouse credit consumption for cost governance

`scripts/validate_governance.sh` turns the gap-analysis query into a **CI gate**
that fails the pipeline if any sensitive column is left unmasked.
