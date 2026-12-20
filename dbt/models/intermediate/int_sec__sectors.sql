-- One row per universe ticker with its sector, applied in priority order
-- (decision 004): ticker override, then SIC rule override, then the
-- Fama-French 12 SIC ranges, then the default Other. ETFs have no SIC code
-- and get no sector.

with universe as (
    select ticker, asset_type
    from {{ ref('universe') }}
),

-- One profile per ticker. XOM has two SEC registrations; the current one
-- (cik_history) is preferred over the predecessor.
profiles as (
    select
        p.ticker,
        p.sic_code,
        p.sic_description,
        row_number() over (
            partition by p.ticker
            order by case when h.role = 'predecessor' then 1 else 0 end
        ) as profile_rank
    from {{ ref('stg_sec__company_profiles') }} p
    left join {{ ref('cik_history') }} h
        on h.ticker = p.ticker
       and h.cik    = p.cik
),

-- Full sector names. Trans and Other are not in the Fama-French file.
sector_names as (
    select distinct sector_short, sector_name
    from {{ ref('sector_mapping') }}
    union all
    select * from (
        values ('Trans', 'Transportation'),
               ('Other', 'Other')
    ) as t(sector_short, sector_name)
),

-- Every possible assignment side by side, so the priority is easy to see
candidates as (
    select
        u.ticker,
        u.asset_type,
        p.sic_code,
        p.sic_description,
        o.sector_short as ticker_override,
        r.sector_short as rule_override,
        m.sector_short as fama_french_sector
    from universe u
    left join profiles p
        on p.ticker = u.ticker
       and p.profile_rank = 1
    left join {{ ref('sector_overrides') }} o
        on o.ticker = u.ticker
    left join {{ ref('sector_rule_overrides') }} r
        on p.sic_code between r.sic_start and r.sic_end
    left join {{ ref('sector_mapping') }} m
        on p.sic_code between m.sic_start and m.sic_end
),

resolved as (
    select
        *,
        case
            when asset_type <> 'Stock' then null
            else coalesce(ticker_override, rule_override, fama_french_sector, 'Other')
        end as sector_short,
        case
            when asset_type <> 'Stock'        then 'not_applicable'
            when ticker_override is not null  then 'ticker_override'
            when rule_override is not null    then 'rule_override'
            when fama_french_sector is not null then 'fama_french'
            else 'default'
        end as sector_source
    from candidates
)

select
    r.ticker,
    r.asset_type,
    r.sic_code,
    r.sic_description  as industry,
    r.sector_short     as sector,
    s.sector_name,
    r.sector_source,
    r.fama_french_sector
from resolved r
left join sector_names s
    on s.sector_short = r.sector_short