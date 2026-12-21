-- Dividend metrics per ticker (Step 10d): trailing 12-month yield, payment
-- frequency, dividend status, and dividend growth streak.
-- Uses split-adjusted dividends (decision 005). The growth streak comes from
-- int_prices__dividend_years, its newest full year (decision 007).

with universe as (
    select ticker, asset_type
    from {{ ref('universe') }}
),

prices as (
    select
        ticker,
        price_date,
        close_price,
        max(price_date) over (partition by ticker) as latest_price_date
    from {{ ref('int_prices__adjusted') }}
),

-- Latest close. Its split multiple is 1, so it is on the same basis as
-- the split-adjusted dividends.
latest_price as (
    select ticker, latest_price_date, close_price as current_price
    from prices
    where price_date = latest_price_date
),

payments as (
    select
        p.ticker,
        p.ex_date,
        p.dividend_amount,
        p.is_special,
        lp.latest_price_date
    from {{ ref('int_prices__dividend_payments') }} p
    join latest_price lp on lp.ticker = p.ticker
),

-- Yield includes specials (cash actually paid); frequency counts only
-- regular payments
ttm as (
    select
        ticker,
        count(*)                 as ttm_payment_count,
        count_if(not is_special) as ttm_regular_count,
        count_if(is_special)     as ttm_special_count,
        sum(dividend_amount)     as ttm_dividends
    from payments
    where ex_date > date_add('year', -1, latest_price_date)
    group by ticker
),

history as (
    select ticker, count(*) as total_payment_count, max(ex_date) as last_ex_date
    from payments
    group by ticker
),

-- The streak as of each ticker's newest full year
streak_calc as (
    select
        ticker,
        first_full_year,
        dividend_year as last_full_year,
        growth_years,
        at_history_limit
    from (
        select
            *,
            row_number() over (partition by ticker order by dividend_year desc) as rn
        from {{ ref('int_prices__dividend_years') }}
    )
    where rn = 1
)

select
    u.ticker,
    u.asset_type,
    lp.latest_price_date                                       as as_of_date,
    lp.current_price,
    coalesce(t.ttm_dividends, 0)                               as ttm_dividends,
    coalesce(t.ttm_dividends, 0) / nullif(lp.current_price, 0) as dividend_yield,
    coalesce(t.ttm_payment_count, 0)                           as ttm_payment_count,
    coalesce(t.ttm_special_count, 0)                           as ttm_special_count,
    case
        when coalesce(t.ttm_regular_count, 0) = 0  then 'None'
        when t.ttm_regular_count >= 10             then 'Monthly'
        when t.ttm_regular_count between 3 and 5   then 'Quarterly'
        when t.ttm_regular_count = 2               then 'Semi-annual'
        when t.ttm_regular_count = 1               then 'Annual'
        else 'Irregular'
    end                                                        as payment_frequency,
    case
        when t.ttm_payment_count > 0   then 'paying'
        when h.total_payment_count > 0 then 'suspended'
        else 'none'
    end                                                        as dividend_status,
    h.last_ex_date,
    case when u.asset_type = 'Stock' then sc.growth_years end  as dividend_growth_years,
    case
        when u.asset_type = 'Stock' then
            cast(sc.growth_years as varchar)
            || case when sc.at_history_limit then '+' else '' end
    end                                                        as dividend_growth_label,
    sc.first_full_year                                         as growth_history_start,
    sc.last_full_year                                          as growth_history_end
from universe u
left join latest_price lp on lp.ticker = u.ticker
left join ttm t           on t.ticker  = u.ticker
left join history h       on h.ticker  = u.ticker
left join streak_calc sc  on sc.ticker = u.ticker