-- Latest day of the screener history: one row per ticker. All logic lives
-- in screener_daily; this only filters it.

{{ config(materialized='view') }}

with latest as (
    select ticker, max(as_of_date) as as_of_date
    from {{ ref('screener_daily') }}
    group by ticker
)

select d.*
from {{ ref('screener_daily') }} d
join latest l
    on  l.ticker     = d.ticker
    and l.as_of_date = d.as_of_date