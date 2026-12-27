#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

: "${common_name:?}"
: "${script_type:?}"

IFACE="$1"
DIR="$2"
SERVER="$3"

NAME="${common_name%%.*}"

FILE="$DIR/$IFACE.$NAME"
HOST="$NAME.$IFACE.$SERVER.home.arpa"

case "$script_type" in
client-connect)
  : "${ifconfig_pool_remote_ip:?}"
  CLIENT_CONFIG="$4"

  V4="push \"route ${IPV4_NETWORK:?} ${IPV4_NETMASK:?}\""
  V6="push \"route-ipv6 ${IPV6_NET:?}\""
  awk -v V4="$V4" -v V6="$V6" '$0 != V4 && $0 != V6' < /run/local/openvpn-server/routes/routes.conf > "$CLIENT_CONFIG"

  umask 0022
  {
    printf -- '%s %s\n' "$ifconfig_pool_remote_ip" "$HOST"
    if [[ -n ${ifconfig_pool_remote_ip6:-} ]]; then
      printf -- '%s %s\n' "$ifconfig_pool_remote_ip6" "$HOST"
    fi
  } | TMPDIR="$DIR" sponge -- "$FILE"
  ;;
client-disconnect)
  rm -fr -- "$FILE"
  ;;
*)
  set -x
  exit 2
  ;;
esac
