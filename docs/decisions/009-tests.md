# 009: Data tests

**Status:** Accepted
**Date:** 2026-12-25

## Decision
- The manual checks from Step 10 are now 15 dbt tests, run with dbt test
- A test is a query that lists bad rows; it passes when none come back
- Simple column tests live in models/marts/_marts__models.yml. Tests with
  their own logic are SQL files in dbt/tests
- No test package added: dbt's built-in tests and plain SQL cover it

## What is tested
- Rows: no duplicate ticker-days, no blank ticker or date, every universe
  ticker present, row counts match price staging per ticker
- Sectors: seven known answers, one or more for each way a sector is
  assigned (ticker override, rule override, Fama-French); no more than
  10% of stocks in Other; ticker overrides still needed
- Prices: close within its 52-week range (0.1% allowed for rounding);
  adjusted prices close to Tiingo's
- Fundamentals: no nonzero annual USD value under $1M; latest and prior
  fiscal years 350 to 380 days apart; market cap, size category, and P/E
  on the newest row only; market cap and P/E filled or blank as decision
  008 says
- Dividends: screener_latest matches int_prices__dividends

## Fail or warn
- 13 tests fail, because a result means our data is wrong
- 2 tests only warn:
  - Ticker overrides still needed: an unneeded override is clutter, the
    sector is the same either way
  - Adjusted prices close to Tiingo's: the difference may be on Tiingo's
    side

## Comparing adjusted prices with Tiingo
- A steady gap is normal: a dividend paid after a load lowers our past
  prices but not the ones Tiingo calculated at load time
- So the test measures how much the gap moves within one ticker and load,
  and warns above 1%
- Largest today: MMM 0.98%, MLI 0.64%, all others under 0.3%
- MMM and MLI move on large dividends (17.39 Solventum spinoff, 3.00
  special). Our factor uses the close before the ex-date; Tiingo's
  numbers fit using the ex-date close

## Found while testing
- MSM: Tiingo's prices in the 2026-11-13 load are 0.73% below ours. This
  matches Tiingo counting the 0.89 dividend twice (2026-11-10 and
  2026-11-11). Our data has it once. No fix needed
- Other holds 3 of 38 stocks: RSG, WM (waste collection), ICFI
  (consulting). Fama-French 12 has no sector for them. A fourth would
  fail the test at the current universe size

## Known limits
- A single missed dividend under about 1% of the price would not trigger
  the Tiingo warning
- Nothing checks yet whether prices or SEC data are out of date. Planned
  with automation (Step 12)
- Fiscal year labels are not tested; the label bug in decision 006 is
  still open

## Verified (2026-12-25)
- All 15 tests pass with no warnings, on 115,878 rows (prices through
  2026-12-18)