#!/usr/bin/env bash
set -euo pipefail
case "$SERVICE" in order|payment|inventory) ;; *) exit 1;; esac
fn="lab-$SERVICE"
alias=live
case "$MODE" in release|rollback) ;; *) echo "::error::Invalid deployment mode"; exit 1;; esac
current=$(aws lambda get-alias --function-name "$fn" --name "$alias" --query FunctionVersion --output text)
weights=$(aws lambda get-alias --function-name "$fn" --name "$alias" --query 'RoutingConfig.AdditionalVersionWeights' --output json)
if ! jq -e '. == null or . == {}' <<< "$weights" >/dev/null; then echo "Existing traffic shift; stop and investigate"; exit 1; fi
if [ "$MODE" = release ]; then
  (cd "applications/$SERVICE" && zip -X -q "$GITHUB_WORKSPACE/lambda.zip" handler.py)
  sha256sum lambda.zip
  aws lambda update-function-code --function-name "$fn" --zip-file fileb://lambda.zip >/dev/null
  aws lambda wait function-updated --function-name "$fn"
  target=$(aws lambda publish-version --function-name "$fn" --description "$GITHUB_SHA" --query Version --output text)
else
  target="$TARGET_VERSION"
  if [[ ! "$target" =~ ^[1-9][0-9]*$ ]]; then
    echo "::error::Rollback requires target_version to be an existing positive numbered Lambda version."
    echo "Current live version: $current"
    aws lambda list-versions-by-function --function-name "$fn" --query 'Versions[?Version!=`$LATEST`].Version' --output table
    exit 1
  fi
  aws lambda get-function --function-name "$fn" --qualifier "$target" >/dev/null
fi
if [ "$current" = "$target" ]; then echo "Already live"; exit 0; fi
jq -n --arg fn "$fn" --arg alias "$alias" --arg current "$current" --arg target "$target" '{version:0.0,Resources:[{Service:{Type:"AWS::Lambda::Function",Properties:{Name:$fn,Alias:$alias,CurrentVersion:$current,TargetVersion:$target}}}]}' > appspec.json
jq -n --rawfile content appspec.json '{revisionType:"AppSpecContent",appSpecContent:{content:$content}}' > revision.json
id=$(aws deploy create-deployment --application-name "$fn" --deployment-group-name live --revision file://revision.json --query deploymentId --output text)
echo "Deployment: $id ($current -> $target)"
# Generate controlled sandbox traffic through the alias, not the unqualified function.
(
  for i in $(seq 1 240); do
    aws lambda invoke --function-name "$fn" --qualifier "$alias" --cli-binary-format raw-in-base64-out --payload '{}' /tmp/lambda-response.json >/dev/null || true
    sleep 3
  done
) &
traffic=$!
trap 'kill "$traffic" 2>/dev/null || true' EXIT
for i in $(seq 1 150); do
  status=$(aws deploy get-deployment --deployment-id "$id" --query deploymentInfo.status --output text)
  echo "$status"
  case "$status" in
    Succeeded)
      actual=$(aws lambda get-alias --function-name "$fn" --name "$alias" --query FunctionVersion --output text)
      test "$actual" = "$target"
      exit 0;;
    Failed|Stopped)
      aws deploy get-deployment --deployment-id "$id" --query 'deploymentInfo.{error:errorInformation,rollback:rollbackInfo}'
      exit 1;;
  esac
  sleep 10
done
echo "Timed out; inspect AWS deployment before retrying"
exit 1
