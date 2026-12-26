-- Checks seven stocks whose sector we already know.
-- Passes when no rows come back.

with expected (ticker, expected_sector) as (
    values
        ('V', 'Money'),
        ('MA', 'Money'),
        ('AAPL', 'BusEq'),
        ('CSX', 'Trans'),
        ('UNP', 'Trans'),
        ('UPS', 'Trans'),
        ('SAIA', 'Trans')
)

select
    expected.ticker,
    expected.expected_sector,
    sectors.sector as actual_sector,
    sectors.sector_source
from expected
left join {{ ref('int_sec__sectors') }} as sectors
    on expected.ticker = sectors.ticker
where sectors.sector is distinct from expected.expected_sector