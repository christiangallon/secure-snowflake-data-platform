-- fct_daily_revenue.sql
-- Gold layer: business-ready daily revenue fact aggregated by region.
-- Materialized as a table in ANALYTICS.MARTS for BI consumption.

with transactions as (

    select * from {{ ref('stg_customer_transactions') }}

),

daily as (

    select
        cast(created_at as date)          as transaction_date,
        region,
        count(*)                          as transaction_count,
        count(distinct customer_email)    as unique_customers,
        sum(amount)                       as gross_revenue,
        avg(amount)                       as avg_order_value
    from transactions
    group by 1, 2

)

select
    transaction_date,
    region,
    transaction_count,
    unique_customers,
    gross_revenue,
    round(avg_order_value, 2) as avg_order_value
from daily
