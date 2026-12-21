#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob dotglob

ACTION="${1:?}"
NETNS="${2:?}"
CONFS=("${3:?}/"*.conf)
FWMARK="${4:?}"

case "$ACTION" in
up)
  ((${#CONFS[@]}))
  ;;
reload | down)
  ;;
*)
  set -x
  exit 2
  ;;
esac

INTERFACES=()
declare -A -- WANTED=()
for CONF in "${CONFS[@]}"; do
  WG="w-$(b3sum --no-names --length 8 <<< "$NETNS$CONF")"
  WG="${WG::15}"
  INTERFACES+=("$WG")
  WANTED["$WG"]=1
done

if [[ $ACTION != reload ]] || [[ ${RECUR:-} != 1 ]]; then
  LINKS="$(ip --netns "$NETNS" --json link show type wireguard | jq --raw-output '.[].ifname')"
  if [[ $ACTION != down ]]; then
    for WG in "${INTERFACES[@]}"; do
      if ! grep --fixed-strings --line-regexp --quiet -- "$WG" <<< "$LINKS"; then
        ip link add dev "$WG" type wireguard
        ip link set dev "$WG" netns "$NETNS"
      fi
    done
  fi
  while read -r WG; do
    if [[ -z $WG ]]; then
      continue
    fi
    if [[ $ACTION == down ]] || [[ -z ${WANTED["$WG"]:-} ]]; then
      ip --netns "$NETNS" link del dev "$WG"
    fi
  done <<< "$LINKS"

  if [[ $ACTION == down ]]; then
    LINKS="$(ip --json link show type wireguard | jq --raw-output '.[].ifname')"
    for WG in "${INTERFACES[@]}"; do
      if grep --fixed-strings --line-regexp --quiet -- "$WG" <<< "$LINKS"; then
        ip link del dev "$WG"
      fi
    done
  elif [[ $ACTION == reload ]]; then
    exec -- env RECUR=1 ip netns exec "$NETNS" "$0" "$@"
  fi
  exit 0
fi

DNS_SERVERS=()
for INDEX in "${!CONFS[@]}"; do
  CONF="${CONFS[$INDEX]}"
  WG="${INTERFACES[$INDEX]}"
  WGC="$(wg-quick strip "$CONF")"
  ip link set dev "$WG" up
  wg syncconf "$WG" /dev/stdin <<< "$WGC"
  wg set "$WG" fwmark "$FWMARK"

  SETTINGS="$(sed -E --quiet -e 's/[[:space:]]*#.*$//' -e '/^[[:space:]]*(Address|DNS)[[:space:]]*=/p' -- "$CONF")"
  declare -A -- ADDRESSES=()
  while IFS='=' read -r KEY VALUE; do
    read -r -a VALUES <<< "${VALUE//,/ }"
    case "${KEY//[[:space:]]/}" in
    Address)
      for ADDR in "${VALUES[@]}"; do
        ADDRESSES["$ADDR"]=1
      done
      ;;
    DNS)
      DNS_SERVERS+=("${VALUES[@]}")
      ;;
    '') ;;
    *)
      set -x
      exit 2
      ;;
    esac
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

  if ((INDEX == 0)); then
    for FAMILY in 4 6; do
      ip "-$FAMILY" route replace default dev "$WG"
    done
  fi
done

{
  if ((${#DNS_SERVERS[@]})); then
    printf -- 'nameserver %s\n' "${DNS_SERVERS[@]}"
  else
    cat -- /etc/local/vnet/netns/resolv.conf
  fi
} > "/etc/netns/$NETNS/resolv.conf"
