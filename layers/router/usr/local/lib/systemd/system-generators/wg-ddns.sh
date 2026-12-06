#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob

RUN="$1"
WANTS="$RUN/timers.target.wants"

NETDEVS='/usr/local/lib/systemd/network'
SEARCH=(sed -E -n -e '/^\[WireGuard\]$/F' -- "$NETDEVS"/*.netdev)
SELECT=(xargs -r -I % -- sed -E -n -e 's/^Name[[:space:]]*=[[:space:]]*(.*)$/\1/p' -- %)
ROWS=$("${SEARCH[@]}" | "${SELECT[@]}")
readarray -t -- NETDEVS <<< "$ROWS"

mkdir -p -- "$WANTS"
for NETDEV in "${NETDEVS[@]}"; do
  NAME=$(systemd-escape -- "$NETDEV")
  ln -sTnf -- /usr/local/lib/systemd/system/1-wg-ddns@.timer "$WANTS/1-wg-ddns@$NAME.timer"
done
