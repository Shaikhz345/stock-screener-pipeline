"""Pull recent daily prices from Tiingo and save the raw data to S3.

Runs two ways: from the terminal (main) or on AWS Lambda (lambda_handler).
"""
import argparse
import csv
import json
import os
import sys
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

import boto3
import requests

TIINGO_URL = "https://api.tiingo.com/tiingo/daily/{ticker}/prices"
TIINGO_KEY_PARAMETER = "/stock-screener/tiingo-api-key"
AWS_REGION = "us-east-1"
GLUE_DATABASE = "stock_screener_raw"
MARKET_TIMEZONE = ZoneInfo("America/New_York")


def get_tiingo_token():
    """Read the Tiingo API key from SSM Parameter Store."""
    ssm = boto3.client("ssm", region_name=AWS_REGION)
    response = ssm.get_parameter(Name=TIINGO_KEY_PARAMETER, WithDecryption=True)
    return response["Parameter"]["Value"]


def load_universe(path="dbt/seeds/universe.csv"):
    with open(path) as f:
        return [row["ticker"] for row in csv.DictReader(f)]


def fetch_prices(ticker, start_date, token):
    resp = requests.get(
        TIINGO_URL.format(ticker=ticker),
        headers={"Authorization": f"Token {token}"},
        params={"startDate": start_date},
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json()


def saved_tickers(s3, bucket, prefix):
    """Return the tickers that already have a file in this S3 folder."""
    response = s3.list_objects_v2(Bucket=bucket, Prefix=prefix)
    keys = [item["Key"] for item in response.get("Contents", [])]
    return {key.removeprefix(prefix).removesuffix(".json") for key in keys}


def register_partition(table_name, ingest_date, location):
    """Tell Athena about a new date folder (replaces MSCK REPAIR TABLE)."""
    glue = boto3.client("glue", region_name=AWS_REGION)
    table = glue.get_table(DatabaseName=GLUE_DATABASE, Name=table_name)["Table"]
    storage = {**table["StorageDescriptor"], "Location": location}
    try:
        glue.create_partition(
            DatabaseName=GLUE_DATABASE,
            TableName=table_name,
            PartitionInput={"Values": [ingest_date], "StorageDescriptor": storage},
        )
        print(f"Partition {ingest_date} added to {table_name}")
    except glue.exceptions.AlreadyExistsException:
        print(f"Partition {ingest_date} already in {table_name}")


def run(days=7, backfill=False, missing_only=False):
    """Pull prices, save one file per ticker to S3, and return a summary."""
    bucket = os.environ["S3_BUCKET"]
    s3 = boto3.client("s3", region_name=AWS_REGION)

    today = datetime.now(MARKET_TIMEZONE).date()
    ingest_date = today.isoformat()
    start_date = (today - timedelta(days=days)).isoformat()
    folder = "daily_prices_backfill" if backfill else "daily_prices"
    prefix = f"raw/tiingo/{folder}/ingest_date={ingest_date}/"

    tickers = load_universe()
    already_saved = set()
    if missing_only:
        already_saved = saved_tickers(s3, bucket, prefix)
        tickers = [t for t in tickers if t not in already_saved]

    print(f"Pulling {len(tickers)} tickers from {start_date} (ingest date {ingest_date})")
    failed = []
    token = get_tiingo_token() if tickers else None
    for ticker in tickers:
        try:
            rows = fetch_prices(ticker, start_date, token)
        except requests.RequestException as e:
            print(f"  {ticker}: FAILED ({e})")
            failed.append(ticker)
            continue

        if not rows:
            print(f"  {ticker}: FAILED (no rows returned)")
            failed.append(ticker)
            continue

        body = "\n".join(json.dumps({"ticker": ticker, **row}) for row in rows)
        s3.put_object(Bucket=bucket, Key=f"{prefix}{ticker}.json", Body=body,
                      ContentType="application/json")
        print(f"  {ticker}: {len(rows)} rows saved")

    succeeded = len(tickers) - len(failed)
    print(f"\nDone: {succeeded} succeeded, {len(failed)} failed")
    if failed:
        print("Failed tickers:", ", ".join(failed))
    if succeeded or already_saved:
        register_partition(f"tiingo_{folder}", ingest_date, f"s3://{bucket}/{prefix}")
    return {"ingest_date": ingest_date, "succeeded": succeeded, "failed": failed}


def lambda_handler(event, context):
    """Entry point for AWS Lambda. Settings arrive in the event."""
    missing_only = event.get("missing_only", False)
    result = run(days=event.get("days", 7), missing_only=missing_only)
    if missing_only and result["failed"]:
        raise RuntimeError(f"Still missing after retry: {', '.join(result['failed'])}")
    return result


def main():
    """Entry point for the terminal."""
    from dotenv import load_dotenv
    load_dotenv()

    parser = argparse.ArgumentParser()
    parser.add_argument("--days", type=int, default=7,
                        help="How many days back to pull")
    parser.add_argument("--backfill", action="store_true",
                        help="Save to the backfill folder instead of the daily folder")
    parser.add_argument("--missing-only", action="store_true",
                        help="Pull only tickers with no file for today")
    args = parser.parse_args()

    result = run(args.days, args.backfill, args.missing_only)
    if result["failed"]:
        sys.exit(1)


if __name__ == "__main__":
    main()