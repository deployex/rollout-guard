#!/usr/bin/env bash
set -euo pipefail

# Polls every host until $VERSION is running everywhere, one of them ghosts it, or
# $TIMEOUT_SECONDS runs out - never on a single check. A version just written to
# current.json has not reached any host yet, so a one-shot check would almost
# always, and wrongly, report failure on a rollout that is simply still in progress.
#
# A pod ghosts a bad version on its own: each DeployEx answers for itself only, so
# every host is checked on every tick, not just the first one that answers.
#
# Indexed arrays only, no associative array (declare -A): a macOS runner's /bin/bash
# is still 3.2 (Apple ships no newer one, for licensing reasons, on its own runners
# too), which has indexed arrays but not associative ones.
HOSTS="$1"
TOKEN="$2"
APP="$3"
VERSION="$4"
TIMEOUT_SECONDS="$5"
POLL_INTERVAL_SECONDS="$6"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

host_list=()
while IFS= read -r line; do
  [ -n "$line" ] && host_list+=("$line")
done <<< "$HOSTS"

if [ "${#host_list[@]}" -eq 0 ]; then
  echo "::error title=No hosts given::The hosts input has no non-blank line. rollout-guard needs at least one DeployEx Agent API base URL, e.g. http://10.0.1.12:5002." >&2
  exit 1
fi

# status_list[i] is the last known status of host_list[i], same index in both.
status_list=()
for host in "${host_list[@]}"; do
  status_list+=("pending")
done

write_output() {
  if [ -n "${GITHUB_OUTPUT:-}" ]; then
    {
      echo "result=$1"
      echo "host-statuses=$2"
    } >> "$GITHUB_OUTPUT"
  fi
}

# host=status pairs, comma separated - simple to build and to read back in
# write-summary.sh, and avoids JSON escaping for what is already plain data.
join_statuses() {
  local out="" i
  for i in "${!host_list[@]}"; do
    out="${out:+${out},}${host_list[$i]}=${status_list[$i]}"
  done
  echo "$out"
}

start_time=$(date +%s)

while true; do
  all_running=true

  for i in "${!host_list[@]}"; do
    host="${host_list[$i]}"
    status=$("${SCRIPT_DIR}/query-host.sh" "$host" "$TOKEN" "$APP" "$VERSION")
    status_list[i]="$status"
    echo "${host}: ${status}"

    case "$status" in
      ghosted)
        echo "::error title=Rollout ghosted::${APP} ${VERSION} was ghosted on ${host}." >&2
        write_output "ghosted" "$(join_statuses)"
        exit 1
        ;;
      unauthorized)
        echo "::error title=Unauthorized::${host} refused the token. Check it carries the read scope and is still listed in DEPLOYEX_API_TOKENS." >&2
        write_output "unauthorized" "$(join_statuses)"
        exit 1
        ;;
      not-found)
        echo "::error title=App not found::${host} does not monitor an app named '${APP}'." >&2
        write_output "not-found" "$(join_statuses)"
        exit 1
        ;;
      running) ;;
      pending | unreachable) all_running=false ;;
    esac
  done

  if [ "$all_running" = true ]; then
    echo "${APP} ${VERSION} is running on every host."
    write_output "running" "$(join_statuses)"
    exit 0
  fi

  elapsed=$(( $(date +%s) - start_time ))
  if [ "$elapsed" -ge "$TIMEOUT_SECONDS" ]; then
    echo "::error title=Timed out::${APP} ${VERSION} did not reach every host within ${TIMEOUT_SECONDS}s. Last status of each host: $(join_statuses)" >&2
    write_output "timed-out" "$(join_statuses)"
    exit 1
  fi

  sleep "$POLL_INTERVAL_SECONDS"
done
