#!/bin/bash
# Create or update the two price ingestion schedules.
# Run from the project root:
#   bash scripts/create_schedules.sh            turns the schedules on
#   bash scripts/create_schedules.sh DISABLED   turns them off
set -euo pipefail

REGION="us-east-1"
STATE="${1:-ENABLED}"

FUNCTION_ARN=$(aws lambda get-function-configuration \
  --function-name stock-screener-ingest-prices \
  --region "$REGION" --query FunctionArn --output text)
ROLE_ARN=$(aws iam get-role \
  --role-name stock-screener-scheduler-role --query Role.Arn --output text)

save_schedule() {
  local name="$1" cron="$2" input="$3" action="create-schedule" target

  if aws scheduler get-schedule --name "$name" --region "$REGION" > /dev/null 2>&1; then
    action="update-schedule"
  fi

  target=$(python -c "
import json, sys
print(json.dumps({'Arn': sys.argv[1], 'RoleArn': sys.argv[2], 'Input': sys.argv[3],
                  'RetryPolicy': {'MaximumRetryAttempts': 0}}))
" "$FUNCTION_ARN" "$ROLE_ARN" "$input")

  aws scheduler "$action" \
    --name "$name" \
    --schedule-expression "$cron" \
    --schedule-expression-timezone "America/New_York" \
    --flexible-time-window Mode=OFF \
    --target "$target" \
    --state "$STATE" \
    --region "$REGION" > /dev/null
  echo "$name: $cron $STATE"
}

save_schedule "stock-screener-prices-main"  "cron(30 20 ? * MON-FRI *)" '{"days": 7}'
save_schedule "stock-screener-prices-retry" "cron(45 21 ? * MON-FRI *)" '{"missing_only": true}'