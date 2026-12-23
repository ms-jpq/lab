#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob dotglob

: "${ENV_NETDEV:?}" "${PROVIDER_ENV:?}" "${CONF_DIR:?}" "${FWMARK:?}"
OWNER="wg:${INVOCATION_ID:?}"

case "$1" in
up | reload)
  CONFS=("$CONF_DIR/"*.conf)
  if ((${#CONFS[@]} != 1)); then
    printf -- 'Expected exactly one .conf in %s\n' "$CONF_DIR" >&2
    exit 1
  fi
  ;;
down)
  WG="$(ip --json --details link show type wireguard | jq --raw-output --arg owner "$OWNER" '.[] | select(.ifalias == $owner) | .ifname')"
  if [[ -n $WG ]]; then
    ip link del dev "$WG"
  fi
  exit 0
  ;;
*)
  set -x
  exit 2
  ;;
esac

CONF="${CONFS[0]}"
WGC="$(wg-quick strip "$CONF")"
SETTINGS="$(sed -E --quiet -e 's/[[:space:]]*#.*$//' -e 's/^[[:space:]]*Address[[:space:]]*=//p' -- "$CONF")"
SETTINGS="${SETTINGS//$'\n'/,}"
ADDRESSES="${SETTINGS//[[:space:]]/}"

: "${ADDRESSES:?}"
IPV4_IF=
IPV6_IF=
IFS=, read -r -a ADDRS <<< "$ADDRESSES"
for ADDR in "${ADDRS[@]}"; do
  case "$ADDR" in
  *:*)
    test -z "$IPV6_IF"
    IPV6_IF="$ADDR"
    ;;
  *.*)
    test -z "$IPV4_IF"
    IPV4_IF="$ADDR"
    ;;
  *)
    printf -- 'Invalid WireGuard address: %s\n' "$ADDR" >&2
    exit 1
    ;;
  esac
done

if [[ $1 == up ]]; then
  ip link add dev "$ENV_NETDEV" type wireguard
  ip link set dev "$ENV_NETDEV" alias "$OWNER"
else
  ip --json --details link show dev "$ENV_NETDEV" type wireguard | jq -e --arg owner "$OWNER" '.[0].ifalias == $owner' > /dev/null
fi
wg syncconf "$ENV_NETDEV" /dev/stdin <<< "$WGC"
wg set "$ENV_NETDEV" fwmark "$FWMARK"

printf -- 'ENV_NETDEV=%s\nIPV4_IF=%s\nIPV6_IF=%s\n' "$ENV_NETDEV" "$IPV4_IF" "$IPV6_IF" > "$PROVIDER_ENV.new"
mv -f -- "$PROVIDER_ENV.new" "$PROVIDER_ENV"
