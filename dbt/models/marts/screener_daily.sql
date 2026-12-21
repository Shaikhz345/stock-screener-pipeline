-- One row per ticker per trading day: the screener history (Step 10f).
-- Pass 1: identity, price, 52-week range, and dividend columns, each as of
-- that day. Pass 2 adds market cap and fundamentals.
-- Split-adjusted values are on today's share basis; multiplying by that
-- day's later_split_multiple puts them back on that day's basis, so they
-- compare directly with that day's actual close.

with prices as (
    select
        ticker,
        price_date,
        close_price,
        split_adj_close,
        later_split_multiple
    from {{ ref('int_prices__adjusted') }}
),

-- 52 weeks = the last 252 trading days, including the current day
price_windows as (
    select
        *,
        max(split_adj_close) over (
            partition by ticker order by price_date
            rows between 251 preceding and current row
        ) as max_split_adj_close_52w,
        min(split_adj_close) over (
            partition by ticker order by price_date
            rows between 251 preceding and current row
        ) as min_split_adj_close_52w,
        count(*) over (
            partition by ticker order by price_date
            rows between 251 preceding and current row
        ) as trading_days_52w
    from prices
),

-- Each day joined to every dividend paid on or before it. The 12-month
-- window uses calendar dates, matching int_prices__dividends.
dividend_windows as (
    select
        p.ticker,
        p.price_date,
        sum(case when d.ex_date > date_add('year', -1, p.price_date)
                 then d.dividend_amount end)                         as ttm_split_adj_dividends,
        count_if(d.ex_date > date_add('year', -1, p.price_date))     as ttm_payment_count,
        count_if(d.ex_date > date_add('year', -1, p.price_date)
                 and not d.is_special)                               as ttm_regular_count,
        count(d.ex_date)                                             as payments_to_date
    from prices p
    left join {{ ref('int_prices__dividend_payments') }} d
        on  d.ticker   = p.ticker
        and d.ex_date <= p.price_date
    group by p.ticker, p.price_date
)

select
    pw.ticker,
    u.company_name,
    u.asset_type,
    s.sic_code,
    s.industry,
    s.sector,
    pw.price_date                                                  as as_of_date,
    pw.close_price                                                 as current_price,
    case when pw.trading_days_52w >= 252
         then pw.max_split_adj_close_52w * pw.later_split_multiple end as week_52_high,
    case when pw.trading_days_52w >= 252
         then pw.min_split_adj_close_52w * pw.later_split_multiple end as week_52_low,
    coalesce(dw.ttm_split_adj_dividends, 0) * pw.later_split_multiple
        / nullif(pw.close_price, 0)                                as dividend_yield,
    case
        when dw.ttm_regular_count = 0            then 'None'
        when dw.ttm_regular_count >= 10          then 'Monthly'
        when dw.ttm_regular_count between 3 and 5 then 'Quarterly'
        when dw.ttm_regular_count = 2            then 'Semi-annual'
        when dw.ttm_regular_count = 1            then 'Annual'
        else 'Irregular'
    end                                                            as payment_frequency,
    case
        when dw.ttm_payment_count > 0 then 'paying'
        when dw.payments_to_date > 0  then 'suspended'
        else 'none'
    end                                                            as dividend_status
from price_windows pw
join {{ ref('universe') }} u
    on u.ticker = pw.ticker
left join {{ ref('int_sec__sectors') }} s
    on s.ticker = pw.ticker
left join dividend_windows dw
    on  dw.ticker     = pw.ticker
    and dw.price_date = pw.price_date