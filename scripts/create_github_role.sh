#!/bin/bash
# Create or update the AWS role that GitHub Actions uses to run dbt.
# Run from the project root: bash scripts/create_github_role.sh
set -euo pipefail

REPO="Shaikhz345/stock-screener-pipeline"
ROLE_NAME="stock-screener-github-dbt-role"
GITHUB_OIDC="token.actions.githubusercontent.com"

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
PROVIDER_ARN="arn:aws:iam::${ACCOUNT_ID}:oidc-provider/${GITHUB_OIDC}"

# How GitHub identifies this repo's main branch when it signs in to AWS.
# Repos created since July 15, 2026 include the owner and repo ID numbers.
SUBJECT=$(curl -fsS "https://api.github.com/repos/${REPO}" | python -c "
import json, sys
repo = json.load(sys.stdin)
owner, name = repo['full_name'].split('/')
if repo['created_at'] >= '2026-07-15':
    owner, name = f\"{owner}@{repo['owner']['id']}\", f\"{name}@{repo['id']}\"
print(f'repo:{owner}/{name}:ref:refs/heads/main')
")

TRUST_POLICY=$(python -c "
import json, sys
provider, oidc, subject = sys.argv[1:]
print(json.dumps({'Version': '2012-10-17', 'Statement': [{
    'Effect': 'Allow',
    'Principal': {'Federated': provider},
    'Action': 'sts:AssumeRoleWithWebIdentity',
    'Condition': {'StringEquals': {f'{oidc}:aud': 'sts.amazonaws.com',
                                   f'{oidc}:sub': subject}}}]}))
" "$PROVIDER_ARN" "$GITHUB_OIDC" "$SUBJECT")

if ! aws iam get-open-id-connect-provider \
    --open-id-connect-provider-arn "$PROVIDER_ARN" > /dev/null 2>&1; then
  aws iam create-open-id-connect-provider \
    --url "https://${GITHUB_OIDC}" \
    --client-id-list sts.amazonaws.com > /dev/null
fi

if aws iam get-role --role-name "$ROLE_NAME" > /dev/null 2>&1; then
  aws iam update-assume-role-policy \
    --role-name "$ROLE_NAME" --policy-document "$TRUST_POLICY"
else
  aws iam create-role \
    --role-name "$ROLE_NAME" \
    --assume-role-policy-document "$TRUST_POLICY" > /dev/null
fi

aws iam put-role-policy \
  --role-name "$ROLE_NAME" \
  --policy-name github-dbt-permissions \
  --policy-document file://infra/iam/github-dbt-permissions.json

echo "Role ready: $ROLE_NAME"
echo "Trusted for: $SUBJECT"