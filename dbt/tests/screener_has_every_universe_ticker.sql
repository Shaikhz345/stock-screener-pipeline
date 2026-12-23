-- Lists any universe ticker missing from the screener.
-- Passes when no rows come back.

select
    universe.ticker,
    universe.company_name
from {{ ref('universe') }} as universe
left join {{ ref('screener_latest') }} as screener
    on universe.ticker = screener.ticker
where screener.ticker is null