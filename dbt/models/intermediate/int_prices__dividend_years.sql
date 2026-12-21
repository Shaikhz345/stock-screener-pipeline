-- One row per ticker per full calendar year: the average regular dividend
-- payment and the dividend growth streak as it stood at the end of that
-- year (decision 007). Used by int_prices__dividends (today's streak) and
-- screener_daily (the streak as of each day).

with prices as (
    select ticker, price_date
    from {{ ref('int_prices__adjusted') }}
),

payments as (
    select ticker, ex_date, dividend_amount, is_special
    from {{ ref('int_prices__dividend_payments') }}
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
    select ty.ticker, ty.first_full_year, t.yr
    from ticker_years ty
    cross join unnest(
        sequence(ty.first_full_year, greatest(ty.first_full_year, ty.last_full_year))
    ) as t(yr)
    where t.yr <= ty.last_full_year
),

-- Average regular payment per year; specials excluded, and the number of
-- payments in a year does not change it
yearly_rates as (
    select
        c.ticker,
        c.first_full_year,
        c.yr as dividend_year,
        coalesce(avg(case when not p.is_special then p.dividend_amount end), 0)
            as avg_regular_payment
    from calendar c
    left join payments p
        on p.ticker = c.ticker
       and year(p.ex_date) = c.yr
    group by c.ticker, c.first_full_year, c.yr
),

-- A year breaks the streak unless its average regular payment beat the
-- year before. Rounding guards against tiny floating-point differences.
flagged as (
    select
        *,
        lag(avg_regular_payment) over (partition by ticker order by dividend_year)
            as prior_avg_payment,
        case
            when lag(avg_regular_payment) over (partition by ticker order by dividend_year) is not null
             and not (round(avg_regular_payment, 6)
                      > round(lag(avg_regular_payment) over (partition by ticker order by dividend_year), 6))
                then dividend_year
        end as break_year
    from yearly_rates
),

-- Most recent break on or before each year
running as (
    select
        *,
        max(break_year) over (
            partition by ticker order by dividend_year
            rows between unbounded preceding and current row
        ) as last_break_year
    from flagged
)

select
    ticker,
    dividend_year,
    avg_regular_payment,
    prior_avg_payment,
    first_full_year,
    -- The first full year has nothing to compare with, so it stays blank
    case
        when dividend_year > first_full_year
            then dividend_year - coalesce(last_break_year, first_full_year)
    end as growth_years,
    -- No break since data began: the real streak may be longer
    (last_break_year is null and dividend_year > first_full_year) as at_history_limit
from running