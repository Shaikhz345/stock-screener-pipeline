-- Lists any ticker whose row count differs between price staging and the screener.
-- Passes when no rows come back.

with staging_counts as (
    select ticker, count(*) as staging_rows
    from {{ ref('stg_tiingo__daily_prices') }}
    group by ticker
),

screener_counts as (
    select ticker, count(*) as screener_rows
    from {{ ref('screener_daily') }}
    group by ticker
)

select
    coalesce(staging_counts.ticker, screener_counts.ticker) as ticker,
    coalesce(staging_rows, 0) as staging_rows,
    coalesce(screener_rows, 0) as screener_rows
from staging_counts
full outer join screener_counts
    on staging_counts.ticker = screener_counts.ticker
where coalesce(staging_rows, 0) <> coalesce(screener_rows, 0)