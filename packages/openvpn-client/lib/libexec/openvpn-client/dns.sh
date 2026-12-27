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

  for KEY in "${!dns_search_domain_@}" "${!dns_server_@}"; do
    case "$KEY" in
    dns_server_*_address_*)
      SERVERS+=("${!KEY}")
      ;;
    dns_search_domain_* | dns_server_*_resolve_domain_*)
      ROUTES+=("~${!KEY}")
      ;;
    *)
      continue
      ;;
    esac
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
