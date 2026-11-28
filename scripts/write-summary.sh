#!/usr/bin/env bash
set -euo pipefail

APP="$1"
VERSION="$2"
RESULT="${3:-unknown}"
HOST_STATUSES="${4:-}"
OUTCOME="${5:-unknown}"

if [ -z "${GITHUB_STEP_SUMMARY:-}" ]; then
  exit 0
fi

case "$RESULT" in
  running) LINE="✅ running on every host" ;;
  ghosted) LINE="❌ ghosted on at least one host" ;;
  timed-out) LINE="❌ timed out before every host was running" ;;
  unauthorized) LINE="❌ a host refused the token" ;;
  not-found) LINE="❌ a host does not monitor this app" ;;
  unreachable) LINE="❌ a host did not answer" ;;
  *) LINE="⚪ ${OUTCOME} (no result - an earlier step didn't get this far)" ;;
esac

{
  echo "### rollout-guard"
  echo
  echo "**${APP} ${VERSION}:** ${LINE}"
  echo

  if [ -n "$HOST_STATUSES" ]; then
    echo "| host | status |"
    echo "|---|---|"
    IFS=',' read -ra pairs <<< "$HOST_STATUSES"
    for pair in "${pairs[@]}"; do
      echo "| \`${pair%%=*}\` | ${pair##*=} |"
    done
  fi
} >> "$GITHUB_STEP_SUMMARY"
