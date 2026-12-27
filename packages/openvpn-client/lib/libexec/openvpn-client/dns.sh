#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

IFACE="$2"
DIR=/run/systemd/network
NETWORK="$DIR/0-$IFACE.network"

case "$1" in
up)
  SERVERS=()
  ROUTES=()
  for KEY in "${!dns_server_1_address_@}"; do
    SERVERS+=("${!KEY}")
  done
  for KEY in "${!dns_search_domain_@}" "${!dns_server_1_resolve_domain_@}"; do
    if [[ ${!KEY} =~ ^[a-zA-Z0-9_.-]+\.home\.arpa$ ]]; then
      ROUTES+=("~${!KEY}")
    fi
  done
  export -- IFACE DNS="${SERVERS[*]}" DOMAINS="${ROUTES[*]}"
  envsubst < /etc/local/openvpn-client/@.network > "$NETWORK"
  ;;
down)
  rm -fr -- "$NETWORK"
  ;;
*)
  set -x
  exit 2
  ;;
esac

flock -- "$DIR" networkctl reload
