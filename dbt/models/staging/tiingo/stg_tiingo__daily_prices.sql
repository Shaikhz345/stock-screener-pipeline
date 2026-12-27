-- One clean row per ticker per trading day, combining the daily

with daily as (
    select *, 'daily' as load_type
    from {{ source('tiingo', 'tiingo_daily_prices') }}
),

backfill as (
    select *, 'backfill' as load_type
    from {{ source('tiingo', 'tiingo_daily_prices_backfill') }}
),

unioned as (
    select * from daily
    union all
    select * from backfill
),

-- Tiingo sometimes sends filler rows for market holidays (volume 0).
-- A real trading day has at least one ticker with volume above 0.
trading_days as (
    select substr("date", 1, 10) as trading_date
    from unioned
    group by substr("date", 1, 10)
    having max(cast(volume as bigint)) > 0
),

ranked as (
    select
        *,
        row_number() over (
            partition by ticker, substr("date", 1, 10)
            order by ingest_date desc, load_type desc
        ) as row_rank
    from unioned
)

select
    ticker,
    cast(substr("date", 1, 10) as date) as price_date,
    open                                as open_price,
    high                                as high_price,
    low                                 as low_price,
    close                               as close_price,
    cast(volume as bigint)              as volume,
    divcash                             as dividend_cash,
    splitfactor                         as split_factor,
    adjclose                            as vendor_adj_close,
    cast(ingest_date as date)           as ingest_date,
    load_type
from ranked
where row_rank = 1
  and substr("date", 1, 10) in (select trading_date from trading_days)