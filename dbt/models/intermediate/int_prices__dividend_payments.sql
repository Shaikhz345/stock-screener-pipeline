-- One row per dividend payment (ex-date) per ticker, split-adjusted,
-- with a flag for special (one-time) payments. Tiingo does not label
-- specials, so they are detected from the payment pattern: a jump above
-- recent payments that drops back on the next payment.
-- Only stocks are checked: ETF distributions vary with their holdings.

with payments as (
    select
        ticker,
        price_date         as ex_date,
        split_adj_dividend as dividend_amount,
        lag(split_adj_dividend, 1)  over (partition by ticker order by price_date) as prev_1,
        lag(split_adj_dividend, 2)  over (partition by ticker order by price_date) as prev_2,
        lag(split_adj_dividend, 3)  over (partition by ticker order by price_date) as prev_3,
        lead(split_adj_dividend, 1) over (partition by ticker order by price_date) as next_amount
    from {{ ref('int_prices__adjusted') }}
    where split_adj_dividend > 0
),

with_baseline as (
    select
        *,
        -- Lowest of the previous 3 payments; a missing one falls back to
        -- the payment itself, so early payments are never flagged
        least(
            coalesce(prev_1, dividend_amount),
            coalesce(prev_2, dividend_amount),
            coalesce(prev_3, dividend_amount)
        ) as baseline_amount
    from payments
)

select
    b.ticker,
    b.ex_date,
    b.dividend_amount,
    b.baseline_amount,
    b.next_amount,
    (
        u.asset_type = 'Stock'
        and b.next_amount is not null
        and b.dividend_amount > 1.25 * b.baseline_amount
        and b.next_amount < b.dividend_amount / 1.1
    ) as is_special
from with_baseline b
join {{ ref('universe') }} u on u.ticker = b.ticker