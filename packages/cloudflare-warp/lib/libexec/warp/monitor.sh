#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

TEST_URI="$(< "${CREDENTIALS_DIRECTORY:?}/warp-monitor.uri")"

CURL=(
  curl
  --fail
  --location
  --max-time 5
  --no-progress-meter
  --output /dev/null
  --proxy socks5://127.0.0.1:40000
  -- "$TEST_URI"
)

while true; do
  if "${CURL[@]}"; then
    systemd-notify -- WATCHDOG=1
  fi
  sleep -- 9
done &

exec -- warp-svc
