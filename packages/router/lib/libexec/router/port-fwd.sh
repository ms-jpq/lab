#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

ACTION="$1"
_MAC_OR_DUID="${2:-}"
ADDRESS="${3:-}"
NAME="${4:-}"

if [[ -z $NAME ]]; then
  exit 0
fi

case "$ACTION" in
add | old)
  if [[ -z ${DNSMASQ_TIME_REMAINING:-} ]]; then
    exit 0
  fi
  ;;
del)
  ;;
*)
  exit 0
  ;;
esac

HOST="$NAME.${DNSMASQ_DOMAIN:-$DOMAIN}"
PORTS="$(awk -F@ -v "HOST=$HOST" 'tolower($1) == tolower(HOST) { print $2 }' < /etc/local/router/forward.conf)"
if [[ -z $PORTS ]]; then
  exit 0
fi

ADDRESSES=("$ADDRESS")
if [[ $ACTION != del ]] && [[ $ADDRESS != *:* ]] && [[ -n ${IPV6_ADDR:-} ]]; then
  ANSWERS="$(dig +short +tries=1 +time=1 "@$IPV6_ADDR" -q "$HOST." -t AAAA)" || ANSWERS=''
  readarray -t -O 1 -- ADDRESSES <<< "$ANSWERS"
fi

RULES=()
for IP in "${ADDRESSES[@]}"; do
  if ! [[ $IP =~ ^[[:xdigit:].:]+$ ]]; then
    continue
  fi

  case "$IP" in
  *.*)
    TABLE=fw_v4
    ;;
  f[cd]*:*)
    TABLE=fw_v6
    ;;
  [23]*:*)
    TABLE=pass_v6
    ;;
  *)
    continue
    ;;
  esac

  while IFS='*:' read -r -- PROTO FROM TO; do
    TO="${TO:-$FROM}"
    if [[ $TABLE == pass_v6 ]]; then
      KEY="$PROTO . $TO . $IP"
      VALUE=''
    else
      KEY="$PROTO . $FROM"
      VALUE=" : $IP . $TO"
    fi

    RULES+=("destroy element inet user $TABLE { $KEY }")
    if [[ $ACTION != del ]]; then
      RULES+=("add element inet user $TABLE { $KEY timeout ${DNSMASQ_TIME_REMAINING}s$VALUE }")
    fi
  done <<< "$PORTS"
done

if ((${#RULES[@]})); then
  printf -- '%s\n' "${RULES[@]}" | nft --file -
fi
