#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

RUN="$1"
for CONF in /etc/local/default/*.netns.env; do
  NAME="${CONF##*/}"
  NAME="${NAME%.netns.env}"
  NS="$(systemd-escape -- "$NAME")"
  IFACE="$(sed -E -n -e 's/^ENV_NETDEV=//p' -- "$CONF")"
  LINK_UNIT="$(systemd-escape --template="1-vnet-link-$NS@.service" -- "$IFACE")"
  export -- NAME NS LINK_UNIT

  SERVICES="$(sed -E -n -e 's/^ENV_NETNS_SERVICES=//p' -- "$CONF")"
  IFS=, read -r -a SERVICES <<< "$SERVICES"
  for SERVICE in "${SERVICES[@]}"; do
    DIR="$RUN/$SERVICE.d"
    mkdir -p -- "$DIR"
    envsubst < /etc/local/netns/1-netns-service.conf > "$DIR/1-netns-service.conf"
  done

  PROVIDER="$(sed -E -n -e 's/^ENV_NETNS_PROVIDER=//p' -- "$CONF")"
  PROVIDER_UNIT="$(systemd-escape --template="1-$PROVIDER-netns@.service" -- "$NAME")"
  MOVE_UNIT="1-netns-move-$(systemd-escape -- "$PROVIDER")@$NS.service"
  export -- PROVIDER_UNIT MOVE_UNIT
  mkdir -p -- "$RUN/$PROVIDER_UNIT.d"
  # shellcheck disable=SC2016
  UNITS='$PROVIDER_UNIT $MOVE_UNIT'
  envsubst "$UNITS" < /etc/local/netns/1-netns-move-@.service > "$RUN/$MOVE_UNIT"
  envsubst "$UNITS" < /etc/local/netns/1-vnet-link-@.service > "$RUN/$LINK_UNIT"
  envsubst < /etc/local/netns/1-netns-lifecycle.conf > "$RUN/$PROVIDER_UNIT.d/1-netns-lifecycle.conf"

  WANTS="$RUN/1-netns@$NS.service.wants"
  mkdir -p -- "$WANTS"
  PORTS="$(sed -E -n -e 's/^ENV_NETNS_PORTS=//p' -- "$CONF")"

  IFS=, read -r -a PORTS <<< "$PORTS"
  for PORT in "${PORTS[@]}"; do
    UNIT="1-netns-proxy-$PORT@$NS"
    cp -- /etc/local/netns/1-netns-proxy-@.service "$RUN/$UNIT.service"
    cp -- /etc/local/netns/1-netns-proxy-@.socket "$RUN/$UNIT.socket"
    ln -sTf -- "../$UNIT.socket" "$WANTS/$UNIT.socket"
  done
done
