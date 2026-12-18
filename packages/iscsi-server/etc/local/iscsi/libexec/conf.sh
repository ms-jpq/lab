#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob dotglob

SOURCE="${1:?}"
OUTPUT="${2:?}"
MACHINE="${3:?}"
EXPORTS="$(sed -E -e '/^[[:space:]]*(#|$)/d' -- /dev/null "$SOURCE"/*.conf | paste --serial --delimiters=, -- -)"
CONFIG="$(/usr/local/libexec/m4.sh -D"ENV_MACHINE=$MACHINE" -D"ENV_BLK_EXPORTS=$EXPORTS" "${0%/*}/../main.m4.yml" | gojq --yaml-input '.')"
sponge -- "$OUTPUT" <<< "$CONFIG"
