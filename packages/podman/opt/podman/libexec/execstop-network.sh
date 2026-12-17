#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

UNIT="$1"
NAME="${UNIT%-*}"
exec -- podman network rm --force -- "systemd-$NAME"
