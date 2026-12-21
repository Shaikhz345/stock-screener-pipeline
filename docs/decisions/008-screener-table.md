# 008: Screener table

**Status:** Accepted
**Date:** 2026-12-20

## Decision
- screener_daily (marts): one row per ticker per trading day, stored as
  a table (Parquet). All screener logic lives here
- screener_latest (marts): a view that keeps each ticker's newest row.
  It only filters, so the two can never disagree
- History was chosen over a snapshot only: analysts can filter the
  history in the dashboard, and the latest view covers the screener page

## Every column is as of its own day
- Only data known on that day is used (no look-ahead)
- Split-adjusted values are on today's share basis; multiplying by that
  day's later_split_multiple puts them back on that day's basis, so they
  compare directly with that day's close

## Pass 1 columns
- Identity: ticker, company_name, asset_type, sic_code, industry, sector,
  as_of_date (sector and industry use today's classification for all dates)
- current_price: that day's close
- week_52_high / week_52_low: highest and lowest close over the last 252
  trading days (split_adj_close, per decision 005). Blank until a ticker
  has 252 days of history (each ticker's first year; all of AMGR, MNZL)
- dividend_yield, payment_frequency, dividend_status: same definitions as
  int_prices__dividends (decision 007), with the 12-month window ending
  on that day

## Removed from the plan
- sector_median_pe and pe_vs_sector: comparing within 50 tickers is too
  thin, and a published benchmark was not worth the added work for now.
  pe_ratio stays
- Insider buying columns (Form 4): not needed; removed from version two

## Known limits
- Frequency excludes specials, and a special is identified by the next
  payment. On historical days a payment later found to be special is
  already excluded. Affects frequency only

## Verified (2026-12-20)
- 115,878 rows (matches price staging); latest view 50 rows, 2026-12-18
- Latest row matches int_prices__dividends exactly (0 differences)
- No close above its 52-week high or below its low; 12,424 blank 52-week
  rows
- NVDA split (2024-06-10): price and 52-week values drop 10x on the same day



## Pass 2a: fundamentals, market cap, P/E (2026-12-20)
- A fiscal year counts as known from the date its numbers were first
  filed (original_filed_date in staging; first_filed_date in annual
  financials, the earliest across that year's metrics). Later re-filings
  do not move this date
- Latest and prior fiscal years are chosen by fiscal_year_end, not by
  label (labels are unreliable, decision 006)
- Columns: latest_fiscal_year, fiscal_year_start, fiscal_year_end,
  revenue_latest_fy, revenue_prior_fy, earnings_latest_fy,
  earnings_prior_fy, payout_ratio
- market_cap, market_cap_category, pe_ratio: each ticker's newest row
  only. Share counts are current only, so older market caps would be
  wrong by every buyback or issuance since. A share count history could
  fill these later
- market_cap_category: Large over $10B, Mid $2B to $10B, Small under $2B
- pe_ratio: market cap / latest-year earnings; blank when earnings are
  zero or negative or share_count_status is not ok

## Verified (2026-12-20, pass 2a)
- 33 stocks with market cap (V, MA, UPS, WSO, TSM blank); 33 of 115,878
  rows
- AAPL switches to fiscal 2025 on 2025-10-31, its 10-K filing date, not
  at year end (no look-ahead)
- Latest and prior fiscal years are 350 to 380 days apart for every stock
- Known display issue: CRM's latest year is labeled 2025; Salesforce
  calls it fiscal 2026 (decision 006 label bug). Values are correct


## Pass 2b: dividend growth years (2026-12-20)
- New model int_prices__dividend_years: one row per stock per full
  calendar year, with the growth streak as it stood at the end of that
  year. One definition, used by both int_prices__dividends (newest year)
  and screener_daily
- dividend_growth_years on each day = the streak through the last full
  calendar year before that day. ETFs blank
- A stock's first full year of data has a blank streak, not 0: there is
  no earlier year to compare with

## Verified (2026-12-20, pass 2b)
- int_prices__dividends unchanged after the refactor (same 11 stocks
  below 8+, same values)
- Newest screener rows match int_prices__dividends (0 differences)
- RSG grows 1 to 8 from 2019 to 2026; MMM reaches 6 in 2024 and drops to
  0 in 2025 after its 2024 cut; both blank 2016 to 2018