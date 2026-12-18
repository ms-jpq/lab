#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

CURL=(
  curl
  --fail
  --location
  --no-progress-meter
  --proxy "$1"
  -- "$2"
)

systemd-notify --ready

while true; do
  "${CURL[@]}" && systemd-notify -- WATCHDOG=1 || :
  sleep -- 9
done
