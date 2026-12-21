#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

RUN="$1"
DEFAULTS="$2"
IFACE="$3"
IPV4_PREFIX="$4"
IGNORE_EXTERNAL="$5"
RECORD="$RUN/$IFACE.env"
CACHE="$RUN/$IFACE.cache"

if [[ -z ${LOCKED:-} ]]; then
  mkdir -v --parents -- "$RUN" >&2
  LOCKED=1 exec -- flock "$RUN" "$0" "$@"
fi

rm -v -fr -- "$RECORD" >&2

RESERVED=("$RUN"/*.env "$DEFAULTS"/*.ip-reserve.env)
NET=''
CUTOFF=$((EPOCHSECONDS - 60))
for FILE in "$RUN"/*.cache; do
  MTIME="$(stat --format=%Y -- "$FILE")"
  if ((MTIME <= CUTOFF)); then
    continue
  fi

  if [[ $FILE == "$CACHE" ]]; then
    NET="$(sed --quiet -- 's/^IPV4_NET=//p' "$FILE")"
  elif ! [[ -f ${FILE%.cache}.env ]]; then
    RESERVED+=("$FILE")
  fi
done

IPV4_A="$(sed --regexp-extended --quiet -- 's/^IPV4_IF=(.+)$/\1/p' /dev/null "${RESERVED[@]}")"
IPV6_A="$(sed --regexp-extended --quiet -- 's/^IPV6_NETWORK=(.+)$/\1/p' /dev/null "$RUN"/*.env "$DEFAULTS"/*.ip-reserve.env)"
readarray -t -- IPV4_ALLOC < <(printf -- '%s' "$IPV4_A")
readarray -t -- IPV6_ALLOC < <(printf -- '%s' "$IPV6_A")

declare -A -- IP6ACC=()
for ROUTE in "${IPV6_ALLOC[@]}"; do
  if [[ -n $ROUTE ]]; then
    IP6ACC["$ROUTE"]=1
  fi
done

N=("${IPV4_ALLOC[@]}")
if ! ((IGNORE_EXTERNAL)); then
  RS="$(ip --json -4 route | jq --raw-output --arg iface "$IFACE" '.[] | select(.dev != $iface) | .dst | select(test("^[0-9]"))')"
  readarray -t -- ROUTES <<< "$RS"
  IS="$(ip --json -4 addr show | jq --raw-output --arg iface "$IFACE" '.[] | select(.ifname != $iface) | .addr_info[] | "\(.local)/\(.prefixlen)"')"
  readarray -t -- INETS <<< "$IS"
  N+=("${ROUTES[@]}" "${INETS[@]}")
fi

NOPE=()
for ROUTE in "${N[@]}"; do
  if [[ -n $ROUTE ]]; then
    NOPE+=("$ROUTE")
  fi
done

ALLOC=("${0%/*}/ip4alloc.py" --no "${NOPE[@]}")
IPV4_IF=''
if [[ $NET == */"$IPV4_PREFIX" ]]; then
  IPV4_IF="$("${ALLOC[@]}" --reservoir "$NET" -- "$IPV4_PREFIX")" || IPV4_IF=''
fi

if [[ -z $IPV4_IF ]]; then
  IPV4_IF="$("${ALLOC[@]}" -- "$IPV4_PREFIX")"
fi
IPV4_ADDR="${IPV4_IF%%/*}"

IPV6_ULA="$("${0%/*}/ula48.sh")"
for ((i = 0; ; i++)); do
  printf -v I -- '%04x' "$i"
  IPV6_NETWORK="$IPV6_ULA:$I"
  if [[ -z ${IP6ACC["$IPV6_NETWORK"]:-} ]]; then
    break
  fi
done
IPV6_ADDR="$IPV6_NETWORK:0000:0000:0000:0001"

IPV4_CALC="$(ipcalc --json -- "$IPV4_IF")"
IPV4_MINADDR="$(jq --exit-status --raw-output '.MINADDR' <<< "$IPV4_CALC")"
IPV4_MINADDR="${IPV4_MINADDR%1}2"
IPV4_MAXADDR="$(jq --exit-status --raw-output '.MAXADDR' <<< "$IPV4_CALC")"
IPV4_NETWORK="$(jq --exit-status --raw-output '.NETWORK' <<< "$IPV4_CALC")"
IPV4_NETMASK="$(jq --exit-status --raw-output '.NETMASK' <<< "$IPV4_CALC")"

tee <<- EOF | sponge -- "$RECORD"
IPV4_IF=$IPV4_IF
IPV4_ADDR=$IPV4_ADDR
IPV4_MINADDR=$IPV4_MINADDR
IPV4_MAXADDR=$IPV4_MAXADDR
IPV4_NETWORK=$IPV4_NETWORK
IPV4_NET=$IPV4_NETWORK/$IPV4_PREFIX
IPV4_NETMASK=$IPV4_NETMASK
IPV4_PREFIX=$IPV4_PREFIX
IPV6_IF=$IPV6_ADDR/64
IPV6_ADDR=$IPV6_ADDR
IPV6_NETWORK=$IPV6_NETWORK
IPV6_NET=$IPV6_NETWORK:0000:0000:0000:0000/64
IPV48_NETWORK=$IPV6_ULA
IPV48_NET=${IPV6_ULA}:0000:0000:0000:0000:0000/48
EOF

exec -- cat -- "$RECORD"
