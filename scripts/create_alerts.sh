#!/bin/bash
# Create or update the failure email for the price ingestion Lambda.
# Run from the project root: bash scripts/create_alerts.sh you@example.com
set -euo pipefail

REGION="us-east-1"
EMAIL="${1:?Add your email: bash scripts/create_alerts.sh zainshaikh723@gmail.com}"

TOPIC_ARN=$(aws sns create-topic \
  --name stock-screener-alerts \
  --region "$REGION" --query TopicArn --output text)

aws sns subscribe \
  --topic-arn "$TOPIC_ARN" \
  --protocol email \
  --notification-endpoint "$EMAIL" \
  --region "$REGION" > /dev/null

aws cloudwatch put-metric-alarm \
  --alarm-name stock-screener-prices-failed \
  --alarm-description "Price ingestion crashed, or tickers are still missing after the retry." \
  --namespace AWS/Lambda \
  --metric-name Errors \
  --dimensions Name=FunctionName,Value=stock-screener-ingest-prices \
  --statistic Sum \
  --period 300 \
  --evaluation-periods 1 \
  --threshold 1 \
  --comparison-operator GreaterThanOrEqualToThreshold \
  --treat-missing-data notBreaching \
  --alarm-actions "$TOPIC_ARN" \
  --region "$REGION"

echo "Alarm created. Check $EMAIL for a confirmation link."