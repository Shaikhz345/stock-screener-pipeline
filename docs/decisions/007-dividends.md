# 007: Dividend metrics

**Status:** Accepted
**Date:** 2026-12-19

## Decision
Two models cover dividends:
- int_prices__dividend_payments: one row per payment (ex-date) per ticker,
  split-adjusted, with an is_special flag
- int_prices__dividends: one row per universe ticker with trailing yield,
  payment frequency, dividend status, and growth streak


## Payout ratio (Step 10d, part 2, 2026-12-19)
- payout_ratio = dividends paid / net income, same fiscal year, in
  int_sec__annual_financials. Both numbers come from the same SEC filing,
  so no share count is needed
- Chosen over TTM dividends / EPS (mixes periods) and TTM dividends x
  shares / net income (blank for V, MA, UPS, WSO). This option fills
  all four multi-class companies
- dividends_paid tag priority (sec_tag_map): 1 PaymentsOfDividendsCommonStock,
  2 PaymentsOfDividends, 3 PaymentsOfOrdinaryDividends (CL, EOG, JNJ, MSM),
  4 DividendsCommonStockCash, 5 DividendsCommonStock, 6 DividendsCash.
  Cash paid comes before dividends declared. PaymentsOfDividendsMinorityInterest
  is excluded (paid to minority owners of subsidiaries)
- PaymentsOfDividends can include preferred dividends (PG: about 3% above
  its common-only figure); accepted
- Blank when net income is zero or negative, or no dividend figure is
  reported (TSLA, SAIA, SNOW). The screener can show 0% for
  dividend_status = none
- Verified: 34 of 37 stocks filled; most 20-80%. Over 100% is real for
  CVX (103.7%) and TXN (100.0%); UPS 96.9%

## Definitions
- dividend_yield: dividends with ex-dates in the last 12 months, divided
  by the latest close. Includes specials (cash actually paid). Stored as
  a decimal (0.025 = 2.5%)
- payment_frequency: regular payments in the last 12 months. 10 or more
  Monthly, 3 to 5 Quarterly, 2 Semi-annual, 1 Annual, 0 None. Quarterly
  is 3 to 5 because ex-dates drift a few days each year
- dividend_status: paying, suspended (paid before, nothing in the last
  12 months, e.g. INTC), or none (never paid: TSLA, SNOW, SAIA)
- dividend_growth_years: consecutive full calendar years in which the
  average regular payment beat the year before. Blank for ETFs, whose
  payouts follow their holdings rather than a company decision

## Why average regular payment, not yearly totals
The first version compared calendar-year totals. Validation showed two
causes of false breaks:
- Ex-date drift: a payment slipping across New Year's gives one year 5
  payments and the next 3 (RSG showed 1 instead of 8+)
- Special dividends inflate one year, so the next looks like a cut
  (EOG showed 1 instead of 8+)
An average is not changed by the number of payments in a year, and
specials are excluded from it.

## Special dividend detection
Tiingo does not label specials. A stock payment is special when it is
more than 25% above the lowest of the previous 3 payments and the next
payment drops back by more than 10%. A real raise stays at its new level,
so it is never flagged (NVDA's 150% raise, MLI's 30% raises). The newest
payment is never flagged until the next one arrives. ETFs are not checked.

## History limit: "8+"
The backfill starts November 2016, so full years are 2017 to 2025: 8
year-over-year comparisons. A streak with no break in that window is
labeled "8+" (computed per ticker, so it stays correct after a longer
backfill). This replaces the original "10+" cap, which our data cannot
reach. JNJ, KO, PG and others have far longer real streaks.

## Known limits
- MMM's 2024 Solventum spinoff appears in Tiingo as a 17.39 cash
  dividend. It is flagged special here. It stays in adj_close (decision
  005) because shareholders did receive that value
- A regular payment and a special on the same ex-date arrive as one
  amount and are flagged together (EOG, July 2021); the year's average
  uses the other payments
- A switch from annual to quarterly payments looks like a special
  (TSM, June 2019)
- TSM dividends are in USD per ADR, so its streak moves with the
  exchange rate as well as with TSMC's decisions

## Verified (2026-12-19)
- 50 rows; all prices present
- Specials flagged: EOG (2021 to 2023), MLI (2017), MMM (2024 spinoff),
  MSM (two in 2020), TSM (2019 false positive)
- EOG and RSG corrected to 8+; MSM 4, MLI 5, MMM 0, NVDA 2, CRM 2,
  ICFI 0, INTC suspended
- No stock has a special in the last 12 months# 007: Dividend metrics

**Status:** Accepted
**Date:** 2026-12-19

## Decision
Two models cover dividends:
- int_prices__dividend_payments: one row per payment (ex-date) per ticker,
  split-adjusted, with an is_special flag
- int_prices__dividends: one row per universe ticker with trailing yield,
  payment frequency, dividend status, and growth streak

Payout ratio needs earnings and is added separately (Step 10d, part 2).

## Definitions
- dividend_yield: dividends with ex-dates in the last 12 months, divided
  by the latest close. Includes specials (cash actually paid). Stored as
  a decimal (0.025 = 2.5%)
- payment_frequency: regular payments in the last 12 months. 10 or more
  Monthly, 3 to 5 Quarterly, 2 Semi-annual, 1 Annual, 0 None. Quarterly
  is 3 to 5 because ex-dates drift a few days each year
- dividend_status: paying, suspended (paid before, nothing in the last
  12 months, e.g. INTC), or none (never paid: TSLA, SNOW, SAIA)
- dividend_growth_years: consecutive full calendar years in which the
  average regular payment beat the year before. Blank for ETFs, whose
  payouts follow their holdings rather than a company decision

## Why average regular payment, not yearly totals
The first version compared calendar-year totals. Validation showed two
causes of false breaks:
- Ex-date drift: a payment slipping across New Year's gives one year 5
  payments and the next 3 (RSG showed 1 instead of 8+)
- Special dividends inflate one year, so the next looks like a cut
  (EOG showed 1 instead of 8+)
An average is not changed by the number of payments in a year, and
specials are excluded from it.

## Special dividend detection
Tiingo does not label specials. A stock payment is special when it is
more than 25% above the lowest of the previous 3 payments and the next
payment drops back by more than 10%. A real raise stays at its new level,
so it is never flagged (NVDA's 150% raise, MLI's 30% raises). The newest
payment is never flagged until the next one arrives. ETFs are not checked.

## History limit: "8+"
The backfill starts November 2016, so full years are 2017 to 2025: 8
year-over-year comparisons. A streak with no break in that window is
labeled "8+" (computed per ticker, so it stays correct after a longer
backfill). This replaces the original "10+" cap, which our data cannot
reach. JNJ, KO, PG and others have far longer real streaks.

## Known limits
- MMM's 2024 Solventum spinoff appears in Tiingo as a 17.39 cash
  dividend. It is flagged special here. It stays in adj_close (decision
  005) because shareholders did receive that value
- A regular payment and a special on the same ex-date arrive as one
  amount and are flagged together (EOG, July 2021); the year's average
  uses the other payments
- A switch from annual to quarterly payments looks like a special
  (TSM, June 2019)
- TSM dividends are in USD per ADR, so its streak moves with the
  exchange rate as well as with TSMC's decisions

## Verified (2026-12-19)
- 50 rows; all prices present
- Specials flagged: EOG (2021 to 2023), MLI (2017), MMM (2024 spinoff),
  MSM (two in 2020), TSM (2019 false positive)
- EOG and RSG corrected to 8+; MSM 4, MLI 5, MMM 0, NVDA 2, CRM 2,
  ICFI 0, INTC suspended
- No stock has a special in the last 12 months


## Streak moved to its own model (2026-12-20)
- The yearly streak calculation now lives in int_prices__dividend_years
  (decision 008, pass 2b). int_prices__dividends reads its newest year.
  Results unchanged