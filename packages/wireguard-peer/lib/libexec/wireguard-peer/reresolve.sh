#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

IFACE="$1"
NETDEV="0-$IFACE.netdev"

ENDPOINT="$(sed -E -n -e 's/^Endpoint=//p' -- "$NETDEV")"
if [[ -n $ENDPOINT ]]; then
  KEY="$(sed -E -n -e 's/^PublicKey=//p' -- "$NETDEV")"
  wg set "$IFACE" peer "$KEY" endpoint "$ENDPOINT"
fi
