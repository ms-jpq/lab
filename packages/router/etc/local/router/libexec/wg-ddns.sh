#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

NETDEV_FILE="$1"
NETDEV="$(sed -E -n -e 's/^Name[[:space:]]*=[[:space:]]*(.*)$/\1/p' -- "$NETDEV_FILE")"

read -r -d '' -- AWK <<- 'AWK' || true
/^\[/ {
  KEY = ENDPOINT = ""
}

/^PublicKey[[:space:]]*=/ {
  KEY = $0
  sub(/^[^=]*=[[:space:]]*/, "", KEY)
}

/^Endpoint[[:space:]]*=/ {
  ENDPOINT = $0
  sub(/^[^=]*=[[:space:]]*/, "", ENDPOINT)
}

KEY && ENDPOINT {
  print KEY, ENDPOINT
  KEY = ENDPOINT = ""
}
AWK

PEERS="$(wg show "$NETDEV" peers)"
awk -- "$AWK" "$NETDEV_FILE" | while read -r KEY ENDPOINT; do
  if grep -Fxq -- "$KEY" <<< "$PEERS"; then
    wg set "$NETDEV" peer "$KEY" endpoint "$ENDPOINT"
  fi
done
