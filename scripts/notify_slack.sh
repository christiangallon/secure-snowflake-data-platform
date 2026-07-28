#!/usr/bin/env bash
###############################################################################
# notify_slack.sh - post a message to Slack via an incoming webhook.
# Usage: ./notify_slack.sh "message text"
# Requires SLACK_WEBHOOK_URL in the environment.
###############################################################################
set -euo pipefail

MESSAGE="${1:-No message provided}"

if [[ -z "${SLACK_WEBHOOK_URL:-}" ]]; then
  echo "SLACK_WEBHOOK_URL not set - skipping Slack notification."
  exit 0
fi

curl -sf -X POST -H 'Content-type: application/json' \
  --data "{\"text\": \":snowflake: ${MESSAGE}\"}" \
  "${SLACK_WEBHOOK_URL}" >/dev/null && echo "Slack notified."
