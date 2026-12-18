#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

OUTPUT="${1:?}"
gojq --yaml-input '.' "${0%/*}/../main.yml" | sponge -- "$OUTPUT"
