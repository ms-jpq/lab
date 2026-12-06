#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

SETTINGS="$1"

read -r -d '' -- JQ <<- 'JQ' || true
.["rpc-whitelist-enabled"] = false
JQ

if [[ -f $SETTINGS ]]; then
  jq --exit-status "$JQ" < "$SETTINGS" | sponge -- "$SETTINGS"
fi
