#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

: "${ENV_NETDEV:?}"
: "${ENV_NETNS_ADDRS:?}"

IFS=, read -r -a ADDRESSES <<< "$ENV_NETNS_ADDRS"
CURRENT="$(ip --json address show dev "$ENV_NETDEV" proto 99 | jq --raw-output '.[].addr_info[] | "\(.local)/\(.prefixlen)"')"

while read -r ADDR; do
  if [[ -n $ADDR ]] && [[ ,$ENV_NETNS_ADDRS, != *,"$ADDR",* ]]; then
    ip address del "$ADDR" dev "$ENV_NETDEV"
  fi
done <<< "$CURRENT"

for ADDR in "${ADDRESSES[@]}"; do
  ip address replace "$ADDR" dev "$ENV_NETDEV" proto 99
done
