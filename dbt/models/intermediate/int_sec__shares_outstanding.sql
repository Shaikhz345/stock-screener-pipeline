-- Latest cover-page share count per stock, with a status explaining when
-- it can't be used. Market cap and P/E are only calculated when status = 'ok'.
-- Multi-class companies (V, MA, UPS, WSO) report shares per class, so their
-- total count is missing or stale; they're left blank by design (Option E).

with share_counts as (
    select
        ticker,
        period_end  as shares_as_of,
        value       as reported_shares,
        filed_date,
        row_number() over (
            partition by ticker
            order by period_end desc, filed_date desc
        ) as row_rank
    from {{ ref('stg_sec__company_facts') }}
    where taxonomy = 'dei'
      and tag      = 'EntityCommonStockSharesOutstanding'
      and unit     = 'shares'
),

latest as (
    select * from share_counts where row_rank = 1
),

stocks as (
    select ticker from {{ ref('universe') }} where asset_type = 'Stock'
),

us_gaap_companies as (
    select distinct ticker from {{ ref('int_sec__annual_financials') }}
)

select
    s.ticker,
    l.reported_shares,
    l.shares_as_of,
    l.filed_date,
    case
        when g.ticker is null                                    then 'not_comparable'
        when l.ticker is null                                    then 'missing'
        when date_diff('day', l.shares_as_of, current_date) > 400 then 'stale'
        else 'ok'
    end as share_count_status,
    case
        when g.ticker is not null
         and l.ticker is not null
         and date_diff('day', l.shares_as_of, current_date) <= 400
        then l.reported_shares
    end as shares_outstanding
from stocks as s
left join latest as l
    on s.ticker = l.ticker
left join us_gaap_companies as g
    on s.ticker = g.ticker