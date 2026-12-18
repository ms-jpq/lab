#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

SOURCE="${1:?}"
OUTPUT="${2:?}"

read-list.sh "$SOURCE" | sponge -- "$OUTPUT"
