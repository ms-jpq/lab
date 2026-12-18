#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob dotglob

rm -f -- /run/avahi/services/static-*.service
for CONF in /etc/avahi/services/*.service; do
  ln -v -sTnfr -- "$CONF" "/run/avahi/services/static-${CONF##*/}"
done
