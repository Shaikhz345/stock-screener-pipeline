-- Lists any latest/prior fiscal year pair that isn't 350 to 380 days apart.
-- Picks the two years the same way screener_daily does.
-- Passes when no rows come back.

with year_changes as (
    select
        ticker,
        min(as_of_date) as first_shown_date
    from {{ ref('screener_daily') }}
    where fiscal_year_end is not null
    group by ticker, fiscal_year_end
),

known_years as (
    select
        y.ticker,
        y.first_shown_date,
        f.fiscal_year_end,
        row_number() over (
            partition by y.ticker, y.first_shown_date
            order by f.fiscal_year_end desc
        ) as year_rank
    from year_changes y
    join {{ ref('int_sec__annual_financials') }} f
        on  f.ticker = y.ticker
        and f.first_filed_date <= y.first_shown_date
),

year_pairs as (
    select
        ticker,
        first_shown_date,
        max(case when year_rank = 1 then fiscal_year_end end) as latest_year_end,
        max(case when year_rank = 2 then fiscal_year_end end) as prior_year_end
    from known_years
    where year_rank <= 2
    group by ticker, first_shown_date
)

select
    *,
    date_diff('day', prior_year_end, latest_year_end) as days_apart
from year_pairs
where date_diff('day', prior_year_end, latest_year_end) not between 350 and 380