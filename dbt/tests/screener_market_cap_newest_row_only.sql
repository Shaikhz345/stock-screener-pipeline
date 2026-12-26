-- Lists any older row that has a market cap, size category, or P/E.
-- Share counts are current only, so these belong on each ticker's newest row.
-- Passes when no rows come back.

with screener as (
    select
        ticker,
        as_of_date,
        market_cap,
        market_cap_category,
        pe_ratio,
        max(as_of_date) over (partition by ticker) as newest_date
    from {{ ref('screener_daily') }}
)

select *
from screener
where as_of_date < newest_date
    and (
        market_cap is not null
        or market_cap_category is not null
        or pe_ratio is not null
    )
    