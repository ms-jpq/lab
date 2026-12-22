#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob dotglob

ACTION="$1"
NETNS="$2"
CONFS=("$3/"*.conf)
FWMARK="$4"
: "${ENV_NETDEV:?}"

[[ /proc/self/ns/net -ef /run/netns/$NETNS ]]
if [[ /proc/self/ns/net -ef /proc/1/ns/net ]]; then
  set -x
  exit 1
fi

case "$ACTION" in
up)
  ((${#CONFS[@]}))
  ;;
reload)
  ;;
down)
  CONFS=()
  ;;
*)
  set -x
  exit 2
  ;;
esac

INTERFACES=()
declare -A -- WANTED=()
for INDEX in "${!CONFS[@]}"; do
  WG="$ENV_NETDEV"
  if ((INDEX)); then
    WG="$ENV_NETDEV-$INDEX"
  fi
  INTERFACES+=("$WG")
  WANTED["$WG"]=1
done

OWNER="1-wg-netns:${INVOCATION_ID:?}"
LINKS="$(ip --json --details link show type wireguard | jq --raw-output --arg owner "$OWNER" '.[] | select(.ifalias == $owner) | .ifname')"
while read -r WG; do
  if [[ -n $WG ]] && [[ -z ${WANTED["$WG"]:-} ]]; then
    ip link del dev "$WG"
  fi
done <<< "$LINKS"

for INDEX in "${!CONFS[@]}"; do
  CONF="${CONFS[$INDEX]}"
  WG="${INTERFACES[$INDEX]}"
  WGC="$(wg-quick strip "$CONF")"
  if ! grep --fixed-strings --line-regexp --quiet -- "$WG" <<< "$LINKS"; then
    ip link add dev "$WG" link-netns /proc/1/ns/net type wireguard
    ip link set dev "$WG" alias "$OWNER"
  fi
  wg syncconf "$WG" /dev/stdin <<< "$WGC"
  wg set "$WG" fwmark "$FWMARK"

  SETTINGS="$(sed -E --quiet -e 's/[[:space:]]*#.*$//' -e 's/^[[:space:]]*Address[[:space:]]*=//p' -- "$CONF")"
  declare -A -- ADDRESSES=()
  while read -r VALUE; do
    read -r -a VALUES <<< "${VALUE//,/ }"
    for ADDR in "${VALUES[@]}"; do
      ADDRESSES["$ADDR"]=1
    done
  done <<< "$SETTINGS"

  CURRENT="$(ip --json addr show dev "$WG" | jq --raw-output '.[].addr_info[] | "\(.local)/\(.prefixlen)"')"
  while read -r ADDR; do
    if [[ -n $ADDR ]] && [[ -z ${ADDRESSES["$ADDR"]:-} ]]; then
      ip addr del "$ADDR" dev "$WG"
    fi
  done <<< "$CURRENT"
  for ADDR in "${!ADDRESSES[@]}"; do
    ip addr replace "$ADDR" dev "$WG"
  done

  if ((INDEX)); then
    ip link set dev "$WG" up
  fi
done
