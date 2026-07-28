{#
    apply_masking_policy.sql
    -------------------------
    Post-hook macro that attaches a Snowflake dynamic-data-masking policy to a
    column on the model's relation. Use in a model config, e.g.:

      {{ config(
          post_hook=apply_masking_policy('customer_email', 'EMAIL_MASK')
      ) }}

    This keeps PII protection version-controlled alongside the transformation
    that produces the sensitive column (governance-as-code).
#}

{% macro apply_masking_policy(column_name, policy_name, policy_schema='GOVERNANCE') %}
    {% set policy_db = 'ANALYTICS_' ~ (env_var('DBT_ENV', 'DEV')) %}
    alter table {{ this }}
      modify column {{ column_name }}
      set masking policy {{ policy_db }}.{{ policy_schema }}.{{ policy_name }}
      force
{% endmacro %}
