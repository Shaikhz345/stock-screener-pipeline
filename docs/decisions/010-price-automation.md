# 010: Automating price ingestion

**Date:** 2026-12-26
**Status:** Accepted, not yet built

## Context

Prices and SEC filings are loaded by running scripts by hand. Prices change
every trading day, so they go stale quickly. Tiingo's free tier allows 50
requests per hour, and the universe has 50 tickers at one request each, so a
full run uses the whole hourly limit.

## Decision

Automate daily price ingestion with AWS Lambda and EventBridge Scheduler.
SEC ingestion stays manual for now.

- **Main run:** 8:30 PM New York time, Monday to Friday, all 50 tickers,
  7-day lookback.
- **Retry run:** 9:45 PM New York time. Calls only tickers with no file in S3
  for that date. Does nothing if none are missing.
- **Dates:** the ingest_date folder uses the New York date, not UTC. At
  8:30 PM in New York it is already the next day in UTC.
- **AWS automatic retries:** turned off, because a rerun within the same hour
  would go over the Tiingo limit.
- **API key:** stored in SSM Parameter Store as a SecureString.
- **Partitions:** registered by the pipeline after each load, replacing manual
  MSCK REPAIR TABLE.
- **Alerts:** email only if tickers are still missing after the retry run,
  or if a run crashes. A data freshness check was considered and left as a
  later improvement.

## Alternatives considered

- **Secrets Manager:** its main advantage is automatic rotation, which one
  low-risk API key does not need. It charges per secret per month; standard
  Parameter Store parameters have no storage charge.
- **Automating SEC too:** companies report results about four times a year,
  and the large files make Lambda harder to use. Left as a later improvement.
- **One run with no retry:** a failed ticker would wait until the next
  weekday.

## Consequences

- A ticker that fails both runs is filled in by the next run, because each run
  looks back 7 days.
- Market holidays still trigger a run. It reloads recent prices, and staging
  keeps only the newest copy.
- Running the script by hand in the same hour as a scheduled run can go over
  the Tiingo limit.
- SEC data still needs a manual refresh.
- The schedule will run for 1 to 2 weeks to prove it works, then be turned off,
  since this is a portfolio project.