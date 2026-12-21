#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

: "${common_name:?}"
: "${dev:?}"
: "${script_type:?}"

DIR="$1"
SERVER="$2"

NAME="${common_name%.home.arpa}"

FILE="$DIR/$dev.$NAME"
HOST="$NAME.$dev.$SERVER.home.arpa"

case "$script_type" in
client-connect)
  : "${ifconfig_pool_remote_ip:?}"
  CLIENT_CONFIG="$3"

  (
    cd -- /run/local/openvpn-server/routes/current
    cat -- internal.conf authorized.conf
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
