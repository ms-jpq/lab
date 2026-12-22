#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

RUN="$1"
for CONF in /etc/local/default/*.netns.env; do
  NAME="${CONF##*/}"
  NS="$(systemd-escape -- "${NAME%.netns.env}")"
  WANTS="$RUN/1-netns@$NS.service.wants"
  mkdir -p -- "$WANTS"
  PORTS="$(sed -n 's/^ENV_NETNS_PORTS=//p' -- "$CONF")"
  IFS=, read -r -a PORTS <<< "$PORTS"
  for PORT in "${PORTS[@]}"; do
    UNIT="1-netns-proxy-$PORT@$NS"
    cp -- /etc/local/netns/1-netns-proxy@.service "$RUN/$UNIT.service"
    cp -- /etc/local/netns/1-netns-proxy@.socket "$RUN/$UNIT.socket"
    ln -sTf -- "../$UNIT.socket" "$WANTS/$UNIT.socket"
  done
done
