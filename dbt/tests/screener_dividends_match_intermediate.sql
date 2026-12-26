-- Lists any ticker whose dividend numbers differ between screener_latest
-- and int_prices__dividends. Passes when no rows come back.

select
    d.ticker,
    d.as_of_date            as dividends_date,
    s.as_of_date            as screener_date,
    d.dividend_yield        as dividends_yield,
    s.dividend_yield        as screener_yield,
    d.payment_frequency     as dividends_frequency,
    s.payment_frequency     as screener_frequency,
    d.dividend_status       as dividends_status,
    s.dividend_status       as screener_status,
    d.dividend_growth_years as dividends_growth_years,
    s.dividend_growth_years as screener_growth_years
from {{ ref('int_prices__dividends') }} d
left join {{ ref('screener_latest') }} s
    on s.ticker = d.ticker
where d.as_of_date is distinct from s.as_of_date
    or abs(coalesce(d.dividend_yield, -1) - coalesce(s.dividend_yield, -1)) > 0.000001
    or d.payment_frequency is distinct from s.payment_frequency
    or d.dividend_status is distinct from s.dividend_status
    or d.dividend_growth_years is distinct from s.dividend_growth_years