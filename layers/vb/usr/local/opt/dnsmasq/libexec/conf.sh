#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

CONF="$1"

cat -- "${0%/*}/../conf.d"/* | envsubst | sponge -- "$CONF"
