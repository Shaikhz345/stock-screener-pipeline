-- Fails if more than 10% of stocks land in the Other sector. ETFs are not counted.
-- Passes when no rows come back.

select
    count_if(sector = 'Other') as other_stocks,
    count(*) as total_stocks,
    array_join(
        array_agg(ticker order by ticker) filter (where sector = 'Other'),
        ', '
    ) as other_tickers
from {{ ref('int_sec__sectors') }}
where sector_source <> 'not_applicable'
having count_if(sector = 'Other') > 0.10 * count(*)