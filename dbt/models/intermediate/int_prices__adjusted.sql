-- Split-adjusted and total-return-adjusted prices, calculated from raw
-- close, split, and dividend data (decision 005). Each day is adjusted
-- for every split and dividend that happened after it.

with prices as (
    select
        ticker,
        price_date,
        close_price,
        dividend_cash,
        split_factor,
        vendor_adj_close,
        ingest_date,
        lag(close_price) over (partition by ticker order by price_date) as prev_close
    from {{ ref('stg_tiingo__daily_prices') }}
),

daily_factors as (
    select
        *,
        -- On an ex-dividend day, earlier prices shrink by the dividend's
        -- share of the previous close
        case
            when dividend_cash > 0 and prev_close > 0 then 1 - dividend_cash / prev_close
            else 1
        end as dividend_factor
    from prices
),

cumulative as (
    select
        *,
        -- Product of every split and dividend factor strictly after this day.
        -- SQL has no product function, so it multiplies by adding logarithms.
        coalesce(exp(sum(ln(split_factor)) over (
            partition by ticker order by price_date desc
            rows between unbounded preceding and 1 preceding
        )), 1) as later_split_multiple,
        coalesce(exp(sum(ln(dividend_factor)) over (
            partition by ticker order by price_date desc
            rows between unbounded preceding and 1 preceding
        )), 1) as later_dividend_multiple
    from daily_factors
)

select
    ticker,
    price_date,
    close_price,
    dividend_cash,
    split_factor,
    close_price / later_split_multiple                            as split_adj_close,
    close_price / later_split_multiple * later_dividend_multiple  as adj_close,
    dividend_cash / later_split_multiple                          as split_adj_dividend,
    later_split_multiple,
    later_dividend_multiple,
    vendor_adj_close,
    ingest_date
from cumulative