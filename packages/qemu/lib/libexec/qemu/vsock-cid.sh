#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

HASH="$(b3sum --no-names --length 4 <<< "$HOSTNAME/$1")"
printf -- '%s\n' "$((3 + 16#$HASH % (2 ** 32 - 4)))"
