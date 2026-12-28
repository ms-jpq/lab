#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

: "${IPV6_NETWORK?}"

MACHINE="$1"
DNSMASQ_CONF="$2"
HOSTS="$3"
DOMAIN="$4"

LO64="$(/run/current-system/sw/lib/libexec/vnet/ip64alloc.sh <<< "$MACHINE")"
IPV6="$IPV6_NETWORK:$LO64"

umask 0022
cp -v -- /etc/local/qemu/dhcp.conf "$DNSMASQ_CONF/dhcp.conf"

sponge -- "$HOSTS/qemu" <<- EOF
$IPV6 _qemu.$DOMAIN
EOF
