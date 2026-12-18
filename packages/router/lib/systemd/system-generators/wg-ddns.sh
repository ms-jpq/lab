#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

RUN="$1"
UPHOLDS="$RUN/systemd-networkd.service.upholds"

mkdir -p -- "$UPHOLDS"
declare -A -- SEEN=()
for NETDEV in /{etc,run,usr/lib}/systemd/network/*.netdev; do
  NAME="${NETDEV##*/}"
  if [[ -n ${SEEN["$NAME"]:-} ]]; then
    continue
  fi
  SEEN["$NAME"]=1
  if grep --quiet --extended-regexp '^\[WireGuard\]$' -- "$NETDEV"; then
    UNIT="$(systemd-escape --path --template 1-wg-ddns@.timer -- "$NETDEV")"
    ln -v -sTnfr -- /etc/systemd/system/1-wg-ddns@.timer "$UPHOLDS/$UNIT"
  fi
done
