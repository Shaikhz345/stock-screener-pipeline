# 008: Screener table

**Status:** Accepted (pass 1 of 2)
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