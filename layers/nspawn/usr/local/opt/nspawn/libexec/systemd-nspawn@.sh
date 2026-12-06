#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob

: "${IPV4_MINADDR?}"
: "${IPV6_NETWORK?}"

MACHINE="$1"
ROOT="$2"
HOSTS="$3"
DOMAIN="$4"

BASE="${0%/*}/.."
CONF='/usr/local/opt/nspawn/conf.d'
SYSTEMD_NETWORK="$ROOT/usr/local/lib/systemd/network"
HOST0="$SYSTEMD_NETWORK/10-container-host0.network"
MVLAN="$SYSTEMD_NETWORK/10-macvlan.network"
LO64="$(/usr/local/opt/network/libexec/ip64alloc.sh <<< "$MACHINE.$HOSTNAME")"

export -- IPV4="$IPV4_MINADDR" IPV6="$IPV6_NETWORK:$LO64" LO64

sponge -- "$HOSTS/nspawn" <<- EOF
$IPV4 _nspawn.$DOMAIN $MACHINE.$DOMAIN
$IPV6 _nspawn.$DOMAIN $MACHINE.$DOMAIN
EOF

cat -- /dev/null "$CONF"/*.nspawn "${ROOT%/*}"/*.nspawn | envsubst | sponge -- "/run/systemd/nspawn/$MACHINE.nspawn"

WRITE_NETWORK=1
for DIR in "$ROOT"{,/usr,/usr/local,/usr/local/lib,/usr/local/lib/systemd,/usr/local/lib/systemd/network}; do
  if [[ -L $DIR ]]; then
    WRITE_NETWORK=0
    break
  fi
done

if ((WRITE_NETWORK)); then
  mkdir -p -- "$SYSTEMD_NETWORK"
  rm -fr -- "$HOST0" "$MVLAN"
  IPV4="$IPV4/24" IPV6="$IPV6/64" envsubst < "$BASE/host0.network" > "$HOST0"
  envsubst < "$BASE/macvlan.network" > "$MVLAN"
  chmod -- o+r "$HOST0" "$MVLAN"
fi

ARGV=(
  systemd-nspawn
  --keep-unit
  --boot
  --notify-ready yes
  -U
  # --private-users pick
  --network-veth
  --link-journal try-host
  --private-users-ownership map
  --settings override
  --machine "$MACHINE"
  --directory "$ROOT"
)
exec -- "${ARGV[@]}"
