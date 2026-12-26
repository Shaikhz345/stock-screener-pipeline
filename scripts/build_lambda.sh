#!/bin/bash
# Build the zip file that runs ingest_prices.py on AWS Lambda.
# Run from the project root: bash scripts/build_lambda.sh
set -euo pipefail

PACKAGE_DIR="build/ingest_prices"
ZIP_FILE="build/ingest_prices.zip"
REQUESTS_VERSION=$(python -c "import requests; print(requests.__version__)")

rm -rf "$PACKAGE_DIR" "$ZIP_FILE"
mkdir -p "$PACKAGE_DIR/dbt/seeds"

python -m pip install "requests==$REQUESTS_VERSION" tzdata \
  --target "$PACKAGE_DIR" \
  --platform manylinux2014_x86_64 \
  --python-version 3.12 \
  --only-binary=:all: \
  --quiet

cp scripts/ingest_prices.py "$PACKAGE_DIR/"
cp dbt/seeds/universe.csv "$PACKAGE_DIR/dbt/seeds/"

(cd "$PACKAGE_DIR" && zip -rq "../ingest_prices.zip" . -x "*__pycache__*")

echo "Built $ZIP_FILE ($(du -h "$ZIP_FILE" | cut -f1 | tr -d ' '))"