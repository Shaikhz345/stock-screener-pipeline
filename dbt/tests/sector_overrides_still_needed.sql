-- Lists ticker overrides that match what Fama-French already gives.
-- These can be removed from the sector_overrides seed. Warns instead of failing.

{{ config(severity='warn') }}

select
    ticker,
    sic_code,
    sector,
    fama_french_sector
from {{ ref('int_sec__sectors') }}
where sector_source = 'ticker_override'
    and sector = fama_french_sector