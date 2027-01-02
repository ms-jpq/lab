#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

STATUS="$(zfs get -H -o value keystatus "$1")" || exit 255
[[ $STATUS != available ]]
