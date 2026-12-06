#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

: "${IPV6_NETWORK?}"

MACHINE="$1"
DNSMASQ_CONF="$2"
HOSTS="$3"
DOMAIN="$4"

LO64="$(/usr/local/opt/network/libexec/ip64alloc.sh <<< "$MACHINE")"
IPV6="$IPV6_NETWORK:$LO64"

cp -v -- "${0%/*}/../dhcp.conf" "$DNSMASQ_CONF/dhcp.conf"

sponge -- "$HOSTS/qemu" <<- EOF
$IPV6 _qemu.$DOMAIN
EOF
