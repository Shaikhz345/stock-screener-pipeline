# 005: Price staging and adjusted prices

**Status:** Accepted
**Date:** 2026-11-15

## Decision
stg_tiingo__daily_prices combines the daily and backfill raw tables
and keeps one row per ticker per trading day. Adjusted prices will be
calculated in dbt from raw columns, not taken from the vendor.

## Deduplication rule
- Group copies by ticker and trading date
- Keep the newest ingest_date
- Tie-breaker for copies pulled the same day: prefer the daily load
- The rule is fixed so results never change between runs

## Why calculate adjusted prices ourselves
- Tiingo's adjClose is recalculated after every new split or dividend
- Daily runs only re-pull 7 days, so older rows would keep outdated
  adjustments, leaving the history on mixed bases
- close, divCash, and splitFactor never change, so overlapping copies
  never conflict
- Recalculating the full history on every run keeps it consistent
- Tiingo's value is kept as vendor_adj_close, only to test our calculation

## Verified on first run (2026-11-15)
- 114,678 rows, matching the backfill total
- 0 duplicate ticker-date pairs
- 300 rows from daily loads (50 tickers x 6 days), 114,378 from backfill



## Adjusted prices verified (2026-12-19)
- int_prices__adjusted calculates split-adjusted and total-return prices
  from close_price, split_factor, and dividend_cash
- AAPL's 2020 4-for-1 split shows no artificial drop in split_adj_close
- Against Tiingo's current adjClose (Dec 19 pull): max difference 0.034%
- Against Tiingo's adjClose stored in the Nov 13 backfill: 0.5% to 1.5%
  drift for dividend payers (UPS, CVX, MRK, XOM, KO), confirming that
  stored vendor adjustments go stale