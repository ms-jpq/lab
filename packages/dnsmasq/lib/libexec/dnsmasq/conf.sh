#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

CONF="$1"

cat -- /etc/local/dnsmasq/conf.d/* | envsubst | sponge -- "$CONF"
