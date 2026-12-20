# 004: Sector mapping

**Status:** Accepted
**Date:** 2026-11-14

## Decision
Map SIC codes to sectors using the Fama-French 12-industry definitions
(reference/Siccodes12.txt, from the Kenneth French Data Library),
converted to config/sector_mapping.csv. Override files correct
misleading assignments.

## Why Fama-French
- Free, widely used in finance research, and based on SIC codes the SEC already provides
- Commercial standards like GICS are licensed and not free

## Findings from the first mapping
- 9 of 38 stocks fell into "Other," including railroads, trucking, waste, and payments
- Fama-French 12 has no transportation sector
- SIC codes misplace some companies (V and MA in business services, MMM and MSA in healthcare)
- Several sectors had only one stock

## Overrides
Applied in priority order: ticker override, then rule override,
then Fama-French, then the default (Other). A sector_source column
records which one applied.
- Rule override (config/sector_rule_overrides.csv): SIC 4000-4799 to a
  new Trans sector (CSX, UNP, UPS, SAIA)
- Ticker overrides (config/sector_overrides.csv), only for true exceptions:
  V, MA to Money; MMM, MSA to Manuf; PG, CL, CHD to NoDur
  (a rule on SIC 2840 would wrongly move ECL)
- Each override records its reason

## Screener rule
pe_vs_sector is only calculated when a sector has at least 3 stocks with
positive earnings; otherwise it is blank

## Quality checks (built in Step 11)
- Flag stocks that fell through to the default sector, sorted by market cap
- Fail if more than 10% of stocks land in Other
- Known-answer test: V and MA must map to Money, AAPL to BusEq

## Trade-offs
- Overrides are manual and must be reviewed when tickers are added
- Small sectors (Chems, Durbl, Money) get no P/E comparison until the universe grows


## Built (Step 10e, 2026-12-20)
- Model: int_sec__sectors, one row per universe ticker (50)
- Columns: sic_code, industry (SEC sic_description), sector, sector_name,
  sector_source, fama_french_sector
- ETFs have no SIC code: sector is blank and sector_source is
  not_applicable. Filter ETFs with asset_type, not sector
- XOM has two SEC registrations; the profile marked current in
  cik_history is used
- fama_french_sector is kept so Step 11 can flag stale ticker overrides
  (an override that matches the Fama-French answer is no longer needed)

## Verified (2026-12-20)
- 50 rows; 12 ETFs not_applicable
- Ticker overrides: V, MA to Money; MMM, MSA to Manuf; PG, CL, CHD to
  NoDur. None is stale
- Rule override: CSX, UNP, UPS, SAIA to Trans
- Other: ICFI, RSG, WM (3 of 38, about 8%, under the 10% limit)
- Sector sizes: BusEq 9, Manuf 5, NoDur 4, Trans 4, Enrgy 3, Hlth 3,
  Shops 3, Other 3, Money 2, Chems 1, Durbl 1
- For 10f: the 3-stock minimum for pe_vs_sector should count stocks with
  a valid P/E (Shops has only 2 because WSO's is blank)