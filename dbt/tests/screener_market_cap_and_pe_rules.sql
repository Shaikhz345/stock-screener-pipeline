-- Lists any ticker whose market cap or P/E is filled when it should be blank,
-- or blank when it should be filled. Passes when no rows come back.

with checks as (
    select
        s.ticker,
        so.share_count_status,
        s.earnings_latest_fy,
        s.market_cap,
        s.pe_ratio,
        coalesce(so.share_count_status = 'ok', false) as should_have_market_cap,
        coalesce(
            so.share_count_status = 'ok' and s.earnings_latest_fy > 0,
            false
        ) as should_have_pe
    from {{ ref('screener_latest') }} s
    left join {{ ref('int_sec__shares_outstanding') }} so
        on so.ticker = s.ticker
)

select *
from checks
where (market_cap is not null) <> should_have_market_cap
    or (pe_ratio is not null) <> should_have_pe