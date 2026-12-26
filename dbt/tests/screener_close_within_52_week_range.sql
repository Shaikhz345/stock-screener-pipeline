-- Lists any day where the close is above its 52-week high or below its 52-week low.
-- Allows a 0.1% gap for rounding. Passes when no rows come back.

select
    ticker,
    as_of_date,
    current_price,
    week_52_high,
    week_52_low
from {{ ref('screener_daily') }}
where current_price > week_52_high * 1.001
    or current_price < week_52_low * 0.999