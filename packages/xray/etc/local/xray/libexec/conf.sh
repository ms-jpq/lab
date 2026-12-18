#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

SOURCE="${1:?}"
OUTPUT="${2:?}"

gojq --yaml-input --exit-status '.server | select(type == "object")' "$SOURCE" | sponge -- "$OUTPUT"
