-- stg_customer_transactions.sql
-- Silver layer: clean, type-cast, and deduplicate raw transactions.
-- Keeps only the latest record per transaction_id (idempotent re-ingestion).

with source as (

    select * from {{ source('raw', 'customer_transactions') }}

),

cleaned as (

    select
        cast(transaction_id as varchar)                       as transaction_id,
        lower(trim(customer_email))                           as customer_email,
        cast(amount as number(18, 2))                         as amount,
        upper(trim(region))                                   as region,
        cast(created_at as timestamp_ntz)                     as created_at,
        row_number() over (
            partition by transaction_id
            order by created_at desc
        )                                                     as _dedupe_rank
    from source
    where transaction_id is not null

)

select
    transaction_id,
    customer_email,
    amount,
    region,
    created_at
from cleaned
where _dedupe_rank = 1
