#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob dotglob

SOURCE="${1:?}"
OUTPUT="${2:?}"

cat -- /dev/null "$SOURCE"/*.exports | sponge -- "$OUTPUT"
