#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

NETDEV_FILE="$1"
NETDEV="$(sed -E -n -e 's/^Name[[:space:]]*=[[:space:]]*(.*)$/\1/p' -- "$NETDEV_FILE")"

if CONF="$(wg showconf "$NETDEV" | sed -E -e '/^ListenPort/d' -e '/^Endpoint/d')"; then
  {
    printf -- '%s\n' "$CONF"
    sed -E -n -e '/^Endpoint/p' -- "$NETDEV_FILE"
  } | wg syncconf "$NETDEV" /dev/fd/0
fi
