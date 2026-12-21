#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

for EXEC in /etc/local/dnsmasq/dhcp-script.d/*; do
  if [[ -x $EXEC ]]; then
    printf -- '%s\0' "$EXEC"
  fi
done | xargs --no-run-if-empty --null -I '%' --max-procs 0 -- env -- '%' "$@"
