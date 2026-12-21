#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

install -d -m 0700 -- /var/lib/local/rclone
exec -- rclone --config /var/lib/local/rclone/rclone.conf "$@"
