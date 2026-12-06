#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

NAME="${0##*/}"
NAME="${NAME%-prune.sh}"

"$NAME" system prune --all --volumes --force
"$NAME" network prune --force
"$NAME" image prune --all --force
