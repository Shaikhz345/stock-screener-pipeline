-- Dividend metrics per ticker (Step 10d, part 1): trailing 12-month yield,
-- payment frequency, dividend status, and dividend growth streak.
-- Uses split-adjusted dividends (decision 005). The growth streak compares
-- each year's average regular payment, so ex-date drift and special
-- dividends do not create false breaks. Payout ratio is added in part 2.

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
        count(*)                  as ttm_payment_count,
        count_if(not is_special)  as ttm_regular_count,
        count_if(is_special)      as ttm_special_count,
        sum(dividend_amount)      as ttm_dividends
    from payments
    where ex_date > date_add('year', -1, latest_price_date)
    group by ticker
),

history as (
    select ticker, count(*) as total_payment_count, max(ex_date) as last_ex_date
    from payments
    group by ticker
),

-- Full calendar years each ticker has price data for. A year counts as full
-- if data starts in the first week of January.
ticker_years as (
    select
        ticker,
        case
            when month(min(price_date)) = 1 and day(min(price_date)) <= 7
                then year(min(price_date))
            else year(min(price_date)) + 1
        end                       as first_full_year,
        year(max(price_date)) - 1 as last_full_year
    from prices
    group by ticker
),

-- One row per ticker per full year, including years with no dividends.
-- greatest() keeps sequence() from failing when there are no full years.
calendar as (
    select ty.ticker, t.yr
    from ticker_years ty
    cross join unnest(
        sequence(ty.first_full_year, greatest(ty.first_full_year, ty.last_full_year))
    ) as t(yr)
    where t.yr <= ty.last_full_year
),

-- Average regular payment per year. An average is not changed by a year
-- having 3 or 5 payments, and specials are excluded.
yearly_rates as (
    select
        c.ticker,
        c.yr as dividend_year,
        coalesce(avg(case when not p.is_special then p.dividend_amount end), 0)
            as avg_regular_payment
    from calendar c
    left join payments p
        on p.ticker = c.ticker
       and year(p.ex_date) = c.yr
    group by c.ticker, c.yr
),

year_changes as (
    select
        ticker,
        dividend_year,
        avg_regular_payment,
        lag(avg_regular_payment) over (partition by ticker order by dividend_year)
            as prior_avg_payment
    from yearly_rates
),

-- A year breaks the streak unless its average regular payment beat the
-- year before. Rounding guards against tiny floating-point differences.
streak as (
    select
        ticker,
        min(dividend_year) as first_full_year,
        max(dividend_year) as last_full_year,
        max(case
                when prior_avg_payment is not null
                 and not (round(avg_regular_payment, 6) > round(prior_avg_payment, 6))
                    then dividend_year
            end)           as last_break_year
    from year_changes
    group by ticker
),

streak_calc as (
    select
        ticker,
        first_full_year,
        last_full_year,
        last_full_year - coalesce(last_break_year, first_full_year) as growth_years,
        -- No break anywhere: the streak may be longer than our data shows
        (last_break_year is null and last_full_year > first_full_year) as at_history_limit
    from streak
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