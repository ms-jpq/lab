#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob
umask 077

IFACE="$1"
DOMAIN="$2"
NETDEV="$3"
DNSMASQD="$4"
CACHE="$5"
VAR="$6"
SERVER_NAME="$(< "${CREDENTIALS_DIRECTORY:?}/$IFACE.wg-server")"
WG_PEERS="$(read-list.sh wg)"

: "${IPV4_NETWORK?}"
: "${IPV4_NETMASK?}"
: "${IPV4_MINADDR?}"
: "${IPV4_PREFIX?}"
: "${IPV4_MAXADDR?}"
: "${IPV48_NET?}"
: "${IPV6_NETWORK?}"
: "${IPV4_NET?}"

SYSTEMD='/run/systemd/network'
SELF='/etc/local/wireguard-server'
SERVER_PRIVATE_KEY="$VAR/self.key"

mkdir -v --parents -- "$SYSTEMD" "$VAR" "$CACHE"
SERVER_PUBLIC_KEY="$(wg pubkey < "$SERVER_PRIVATE_KEY")"
rm -v --force --recursive -- "${CACHE:?}"/*

# shellcheck disable=SC2086
printf -v V4_NET -- '%02x' ${IPV4_NETWORK//./ }
# shellcheck disable=SC2086
printf -v V4_MASK -- '%02x' ${IPV4_NETMASK//./ }

declare -A -- SEEN
SEEN=(
  ["$IPV4_MINADDR/$IPV4_PREFIX"]=1
  ["$IPV4_MAXADDR/$IPV4_PREFIX"]=1
)

WG_IDS=()
WG_LINES=()
DNSMASQ_HOSTS=()

export -- DOMAIN IPV6 IPV4 SERVER_PUBLIC_KEY SERVER_NAME CLIENT_PRIVATE_KEY CLIENT_SHARED_KEY
MACHINE_ULA="$IPV48_NET"

P="$(sort --unique <<< "$WG_PEERS")"
readarray -t -- PEERS <<< "$P"
for PEER in "${PEERS[@]}"; do
  PEER="$(printf -- '%s' "${PEER//[[:space:]]/''}" | jq --slurp --raw-input --raw-output '@uri')"
  if [[ -z $PEER ]]; then
    continue
  fi

  IPV6="$IPV6_NETWORK:$(/run/current-system/sw/lib/libexec/vnet/ip64alloc.sh <<< "$PEER")/48"

  for ((I = 0; ; I++)); do
    ID="$I-$PEER"
    CIFACE="w-$HOSTNAME"
    CLIENT_PRIVATE_KEY="$VAR/peer-$ID.key"
    CLIENT_SHARED_KEY="$VAR/peer-$ID.psk"

    B3="0x$(b3sum --no-names --length 4 <<< "$ID")"
    printf -v HEX_32 -- '%08x' $((B3 & ~"0x$V4_MASK" | "0x$V4_NET"))

    IPV4_OCTETS="$(perl -CASD -wpe 's/(.{2})/0x$1 /g' <<< "$HEX_32")"
    # shellcheck disable=SC2086
    printf -v IPV4 -- '%d.%d.%d.%d' $IPV4_OCTETS
    IPV4="$IPV4/$IPV4_PREFIX"

    if [[ -z ${SEEN["$IPV6"]:-} ]] && [[ -z ${SEEN["$IPV4"]:-} ]]; then
      SEEN["$IPV6"]="$ID"
      SEEN["$IPV4"]="$ID"
      WG_IDS+=("$ID")
      DNSMASQ_HOSTS+=("${IPV4%%/*} $PEER.wg" "${IPV6%%/*} $PEER.wg")

      if ! [[ -f $CLIENT_PRIVATE_KEY ]]; then
        wg genkey > "$CLIENT_PRIVATE_KEY"
      fi
      if ! [[ -f $CLIENT_SHARED_KEY ]]; then
        wg genpsk > "$CLIENT_SHARED_KEY"
      fi

      CLIENT_PRIVATE_KEY="$(< "$CLIENT_PRIVATE_KEY")"
      CLIENT_PUBLIC_KEY="$(wg pubkey <<< "$CLIENT_PRIVATE_KEY")"
      CLIENT_SHARED_KEY="$(< "$CLIENT_SHARED_KEY")"

      WG_LINES+=("[$ID, $CLIENT_PUBLIC_KEY, $CLIENT_SHARED_KEY, ${IPV6%%/*}/128, ${IPV4%%/*}/32]")

      CONF="$(envsubst < "$SELF/peer.conf")"
      QR="$(qrencode --type utf8 <<< "$CONF")"
      {
        readarray -t -- LINES <<< "$QR"
        printf -- '%s\n\n\n' "$CONF"
        for LINE in "${LINES[@]}"; do
          printf -- '%s\n' "# $LINE"
        done
      } | sponge -- "$CACHE/$ID.txt"

      HTML_TITLE="$ID" HTML_PRE="$CONF" HTML_CODE="$QR" envsubst < "$SELF/peer.html" | sponge -- "$CACHE/$ID.html"
      IFACE="$CIFACE" IPV6_IF="$MACHINE_ULA" IPV4_IF="$IPV4_NET" envsubst < "$SELF/peer.netdev" | sponge -- "$CACHE/$ID.netdev"
      IPV6_IF="$IPV6" IPV4_IF="$IPV4" IFACE="$CIFACE" DOMAIN="$HOSTNAME.home.arpa" envsubst < "$SELF/@.network" | sponge -- "$CACHE/$ID.network"
      break
    fi
  done
done

M4=/run/current-system/sw/lib/libexec/m4/m4.sh
IFS=$'\n'
sponge -- "$DNSMASQD" <<< "${DNSMASQ_HOSTS[*]}"
IFS=','
printf -- '%s\n' "ENV_IFACE=$IFACE" "SEC_SERVER_KEY=$SERVER_PRIVATE_KEY" "SEC_PEER=${WG_LINES[*]}" | "$M4" "$SELF/@.netdev" | sponge -- "$NETDEV"
printf -- '%s\n' "ENV_TITLE=$IFACE" "SEC_PEER=${WG_IDS[*]}" | "$M4" "$SELF/index.html" | sponge -- "$CACHE/index.html"

export -- DNSMASQD NETDEV CACHE
envsubst < "$SELF/tmpfiles.d/permissions.conf" | systemd-tmpfiles --create -- -
