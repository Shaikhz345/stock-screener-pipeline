# Stock Screener Data Pipeline

[![dbt nightly](https://github.com/Shaikhz345/stock-screener-pipeline/actions/workflows/dbt.yml/badge.svg)](https://github.com/Shaikhz345/stock-screener-pipeline/actions/workflows/dbt.yml)

A serverless AWS pipeline that loads daily stock prices and SEC filings, models them with dbt, and produces one tested table for screening stocks by price, valuation, dividends, and financials.

It covers 50 tickers (38 stocks and 12 ETFs) with 10 years of daily history: more than 116,000 rows, 12 dbt models, and 15 data tests. Prices and dbt run on a schedule; SEC filings are refreshed by hand.

**Built with:** Python, SQL, dbt, AWS (Lambda, S3, Athena, Glue, EventBridge, IAM, Parameter Store, CloudWatch, SNS), GitHub Actions

## Architecture

```mermaid
flowchart TD
    tiingo["Tiingo API<br/>daily prices"] --> lambda["AWS Lambda<br/>weekday evenings"]
    sec["SEC EDGAR<br/>company filings"] --> manual["Python scripts<br/>run by hand"]
    lambda --> s3[("S3<br/>raw files")]
    manual --> s3
    s3 --> athena["Athena<br/>raw tables"]
    athena --> dbt
    subgraph dbt["dbt on GitHub Actions, nightly"]
        direction LR
        staging["Staging<br/>clean, remove<br/>duplicates"] --> intermediate["Intermediate<br/>prices, financials,<br/>dividends, sectors"]
        intermediate --> marts["Marts<br/>screener tables"]
        marts --> tests["15 data<br/>tests"]
    end
    lambda -. "on failure" .-> alert["Email alert"]
    dbt -. "on failure" .-> alert
```

## How it works

| New York time, weekdays | Step | Runs on |
|---|---|---|
| 8:30 PM | Load the last 7 days of prices for all 50 tickers | AWS Lambda |
| 9:45 PM | Retry only the tickers that are missing | AWS Lambda |
| 10:17 PM (11:17 PM in summer) | Build all dbt models, then run all tests | GitHub Actions |

- **Output:** `screener_daily` has one row per ticker per trading day, and `screener_latest` has only the newest day.
- **Failures:** an email goes out if the price load crashes, tickers are still missing after the retry, or a dbt model or test fails.
- **Security:** GitHub signs in to AWS with temporary credentials, so no AWS keys are stored in GitHub. Each part has its own role with only the access it needs.

## Problems solved

- **Fake holiday prices:** the price API returned rows for two ETFs on Christmas Day. Staging now keeps a date only if at least one ticker traded.
- **Millions reported as dollars:** one SEC filing listed net income as 4,801 instead of 4,801,000,000. The model skips implausibly small annual figures, and a test checks for them.
- **Stale adjusted prices:** stored vendor prices drifted by up to 1.5% in a month as new dividends were paid. The pipeline calculates its own from raw prices, dividends, and splits.
- **No future data in past rows:** a fiscal year's results appear from the date they were filed, not the date the year ended.

The reasoning behind each major choice is in [docs/decisions](docs/decisions).

## Running it

You need Python 3.12, an AWS account with the CLI set up, and a free Tiingo API key saved in Parameter Store as `/stock-screener/tiingo-api-key`. Replace the bucket name `zs-stock-screener-data` with your own throughout the repository.

```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env    # then fill in your values

# Create the raw tables first by running the files in sql/athena/
python scripts/ingest_prices.py --backfill --days 3650
python scripts/ingest_sec.py
python scripts/flatten_sec_facts.py
python scripts/flatten_sec_profiles.py

# Run MSCK REPAIR TABLE on each raw table in Athena, then:
cd dbt && dbt seed && dbt run && dbt test
```

## Known limits

- Market cap and P/E are on each ticker's newest row only, and are blank for five stocks with several share classes or foreign-currency reporting.
- A few fiscal year labels are off by one. The values are correct.

## Next steps

- Automate the SEC refresh and add a data freshness check
- Add historical share counts, so P/E has a history too
- Add more stocks and halal screening labels
- Manage the AWS setup with Terraform

## Data sources

[Tiingo](https://www.tiingo.com) for prices and [SEC EDGAR](https://www.sec.gov/edgar) for filings. Tiingo's free plan is for internal use only, so no price data is stored here. This is a portfolio project, not investment advice.
