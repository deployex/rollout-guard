#!/usr/bin/env bash
set -euo pipefail

# One check of one host's Agent API, classified into exactly one word on stdout:
#   running      - every instance of the app is on $VERSION and status "running"
#   ghosted      - $VERSION is in the app's ghosted_versions
#   pending      - reachable, neither of the above yet (still rolling out)
#   not-found    - the host doesn't monitor an app with this name
#   unauthorized - the token was refused (wrong token, or missing the read scope)
#   unreachable  - no HTTP response at all (network, DNS, connection refused)
#
# Never fails on its own: an app mid-rollout, or a host that is briefly
# unreachable, is data for the caller to act on, not a script error.
#
# The token comes from the environment (ROLLOUT_GUARD_TOKEN), not from an
# argument, and reaches curl on its stdin: the arguments of a process are
# readable by every other process of the machine, which on a self-hosted
# runner shared between jobs is not only this job.
HOST="$1"
APP="$2"
VERSION="$3"
TOKEN="${ROLLOUT_GUARD_TOKEN:?ROLLOUT_GUARD_TOKEN is not set}"

body_file=$(mktemp)
trap 'rm -f "$body_file"' EXIT

status=$(curl -s -o "$body_file" -w '%{http_code}' --max-time 10 \
  -H @- \
  "${HOST%/}/v1/apps/${APP}" <<< "Authorization: Bearer ${TOKEN}") || status="000"

case "$status" in
  200)
    body=$(cat "$body_file")

    if echo "$body" | jq -e --arg v "$VERSION" '.ghosted_versions | index($v) != null' > /dev/null 2>&1; then
      echo "ghosted"
      exit 0
    fi

    if echo "$body" | jq -e --arg v "$VERSION" \
         '(.instances | length) == .replicas and all(.instances[]; .version == $v and .status == "running")' \
         > /dev/null 2>&1
    then
      echo "running"
    else
      echo "pending"
    fi
    ;;
  401 | 403) echo "unauthorized" ;;
  404) echo "not-found" ;;
  *) echo "unreachable" ;;
esac
