-- One row per ticker per trading day: the screener history (Step 10f).
-- Every column is as of that day. Split-adjusted values are on today's
-- share basis; multiplying by that day's later_split_multiple puts them
-- back on that day's basis.
-- Market cap, size category, and P/E are on each ticker's newest row only:
-- share counts are current only (decision 008).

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
        ) as trading_days_52w,
        max(price_date) over (partition by ticker) as ticker_latest_date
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
),

-- Each day joined to every fiscal year whose annual report had been filed
-- by then. Rank 1 is the latest known year, rank 2 the year before,
-- ordered by end date because labels are unreliable (decision 006).
known_years as (
    select
        p.ticker,
        p.price_date,
        f.fiscal_year,
        f.fiscal_year_start,
        f.fiscal_year_end,
        f.revenue,
        f.net_income,
        f.payout_ratio,
        row_number() over (
            partition by p.ticker, p.price_date
            order by f.fiscal_year_end desc
        ) as year_rank
    from prices p
    join {{ ref('int_sec__annual_financials') }} f
        on  f.ticker           = p.ticker
        and f.first_filed_date <= p.price_date
),

fundamentals as (
    select
        ticker,
        price_date,
        max(case when year_rank = 1 then fiscal_year end)       as latest_fiscal_year,
        max(case when year_rank = 1 then fiscal_year_start end) as fiscal_year_start,
        max(case when year_rank = 1 then fiscal_year_end end)   as fiscal_year_end,
        max(case when year_rank = 1 then revenue end)           as revenue_latest_fy,
        max(case when year_rank = 2 then revenue end)           as revenue_prior_fy,
        max(case when year_rank = 1 then net_income end)        as earnings_latest_fy,
        max(case when year_rank = 2 then net_income end)        as earnings_prior_fy,
        max(case when year_rank = 1 then payout_ratio end)      as payout_ratio
    from known_years
    where year_rank <= 2
    group by ticker, price_date
),

combined as (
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
        -- Newest row only: share counts are current only
        case when pw.price_date = pw.ticker_latest_date
             then pw.close_price * so.shares_outstanding end           as market_cap,
        f.latest_fiscal_year,
        f.fiscal_year_start,
        f.fiscal_year_end,
        f.revenue_latest_fy,
        f.revenue_prior_fy,
        f.earnings_latest_fy,
        f.earnings_prior_fy,
        coalesce(dw.ttm_split_adj_dividends, 0) * pw.later_split_multiple
            / nullif(pw.close_price, 0)                                as dividend_yield,
        f.payout_ratio,
        -- Streak through the last full calendar year before this day; ETFs blank
        case when u.asset_type = 'Stock' then dy.growth_years end      as dividend_growth_years,
        case
            when dw.ttm_regular_count = 0             then 'None'
            when dw.ttm_regular_count >= 10           then 'Monthly'
            when dw.ttm_regular_count between 3 and 5 then 'Quarterly'
            when dw.ttm_regular_count = 2             then 'Semi-annual'
            when dw.ttm_regular_count = 1             then 'Annual'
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
    left join fundamentals f
        on  f.ticker     = pw.ticker
        and f.price_date = pw.price_date
    left join {{ ref('int_sec__shares_outstanding') }} so
        on so.ticker = pw.ticker
    left join {{ ref('int_prices__dividend_years') }} dy
        on  dy.ticker        = pw.ticker
        and dy.dividend_year = year(pw.price_date) - 1    
)

select
    ticker,
    company_name,
    asset_type,
    sic_code,
    industry,
    sector,
    as_of_date,
    current_price,
    week_52_high,
    week_52_low,
    market_cap,
    case
        when market_cap > 10e9  then 'Large'
        when market_cap >= 2e9  then 'Mid'
        when market_cap > 0     then 'Small'
    end                                                    as market_cap_category,
    latest_fiscal_year,
    fiscal_year_start,
    fiscal_year_end,
    revenue_latest_fy,
    revenue_prior_fy,
    earnings_latest_fy,
    earnings_prior_fy,
    -- Blank when earnings are zero or negative, or market cap is blank
    case when earnings_latest_fy > 0
         then market_cap / earnings_latest_fy end           as pe_ratio,
    dividend_yield,
    payout_ratio,
    dividend_growth_years,
    payment_frequency,
    dividend_status
from combined