-- Lists any company-year with a nonzero dollar value under $1M.
-- Usually means a filing reported millions but labeled them as dollars.
-- Passes when no rows come back.

select
    ticker,
    first_filed_date,
    revenue,
    net_income,
    dividends_paid
from {{ ref('int_sec__annual_financials') }}
where (revenue <> 0 and abs(revenue) < 1000000)
    or (net_income <> 0 and abs(net_income) < 1000000)
    or (dividends_paid <> 0 and abs(dividends_paid) < 1000000)