# 006: Annual financials

**Status:** Accepted
**Date:** 2026-11-15

## Decision
int_sec__annual_financials builds one row per company per fiscal year with
revenue, net income, and diluted EPS from SEC company facts.

## How numbers are chosen
- A seed (sec_tag_map.csv) lists which SEC tags count as each metric, with
  a priority when a company reports more than one
- Only full-year figures are used: duration periods of 350 to 380 days,
  which covers 52-week and 53-week fiscal years
- revenue_tag records which tag was used, so choices can be audited

## Fiscal year labels
- The SEC's fiscal year field describes the filing, not the period
- Companies name fiscal years differently: Nvidia by the year a period
  ends, Home Depot by the year it starts
- Each period is first reported in its own annual report, so the fiscal
  year of the earliest filing is the period's true fiscal year
  (original_filing_fiscal_year in staging)

## Companies whose SEC registration changed
- ExxonMobil moved to a new holding company with a new CIK in 2026; its
  history stayed under the old CIK
- A seed (cik_history.csv) lists every CIK a ticker has used. Financial
  facts are pulled for all of them and combined under one ticker
- Caught by a coverage check: XOM was missing from the first build

## Known gaps and decisions
- Visa reports EPS by share class only, so eps_diluted is blank for V.
  Decision: P/E will be calculated as market cap / net income for every
  company. eps_diluted is kept as a cross-check
- TSM is excluded (IFRS and New Taiwan dollars), per decision 003
- Periods first reported before a company's earliest SEC data may carry
  a later fiscal year label; this only affects the oldest years

## Verified (2026-11-15)
- 37 companies (all stocks except TSM)
- Fiscal year labels correct for AAPL, NVDA, HD, and JNJ
- XOM history restored from its predecessor CIK


## Shares outstanding (2026-12-19)
- Multi-class companies (V, MA, UPS, WSO) report cover-page shares per
  class, so no current total share count exists in the flattened data
- Options considered: manual overrides, parsing per-class filing data,
  diluted weighted-average shares, a paid vendor, or leaving them blank
- Decision: leave market cap and P/E blank for these companies (Option E)
- Rule, not a list: share_count_status marks counts as missing, stale
  (over 400 days old), or not_comparable (no US-GAAP financials, e.g. TSM).
  Market cap and P/E use only counts with status ok
- This supersedes the earlier plan to cover V via market cap / net income;
  V's P/E will also be blank


## Units errors in filings (2026-12-19)
- MDT's August 2026 filing reported net income in millions labeled as
  dollars (4,801 instead of 4,801,000,000). Staging keeps the latest
  filing, so the bad values replaced the good ones for 2022-2026
- Rule: a nonzero full-year USD figure under $1M is skipped, so the next
  tag in priority is used. MDT falls back to ProfitLoss (about 0.75%
  higher; includes minority owners' share)
- Trade-off: a genuine result under $1M would also be skipped; not
  realistic for this universe
- net_income_tag added for audit. Verified: no company has net income
  under $1M after the fix

## Known issue: duplicate fiscal year labels (found 2026-12-19, not fixed)
- original_filing_fiscal_year is calculated per tag, so when a company
  switches tags, older periods take the new filing's year. Clusters in
  2009 (first XBRL year) and 2018 (new revenue tags)
- Recent duplicates affect CRM 2025, SAIA 2024, ECL 2023, ORCL 2023,
  NVDA 2022, SNOW 2022. Latest-year metrics are unaffected (chosen by
  fiscal_year_end); prior-year columns would be. Deferred: 10f selects
  latest and prior years by fiscal_year_end, not by label