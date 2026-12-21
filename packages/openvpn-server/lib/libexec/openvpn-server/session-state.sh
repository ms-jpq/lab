#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

: "${common_name:?}"
: "${script_type:?}"

IFACE="$1"
DIR="$2"
SERVER="$3"

NAME="${common_name%.home.arpa}"

FILE="$DIR/$IFACE.$NAME"
HOST="$NAME.$IFACE.$SERVER.home.arpa"

case "$script_type" in
client-connect)
  : "${ifconfig_pool_remote_ip:?}"
  CLIENT_CONFIG="$4"

  (
    cd -- /run/local/openvpn-server/routes/current
    cat -- transit.conf authorized.conf
  ) > "$CLIENT_CONFIG"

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
