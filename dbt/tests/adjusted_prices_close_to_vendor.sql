-- Compares our adjusted prices with Tiingo's, per ticker and load.
-- A steady gap is normal (dividends paid since the load). A gap that moves
-- more than 1% within a load is not. Warns instead of failing.

{{ config(severity='warn') }}

with ratios as (
    select
        ticker,
        ingest_date,
        adj_close / vendor_adj_close as ratio
    from {{ ref('int_prices__adjusted') }}
    where vendor_adj_close > 0
)

select
    ticker,
    ingest_date,
    round((max(ratio) / min(ratio) - 1) * 100, 4) as spread_pct
from ratios
group by ticker, ingest_date
having max(ratio) / min(ratio) - 1 > 0.01