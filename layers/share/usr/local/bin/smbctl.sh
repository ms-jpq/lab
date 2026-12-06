#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

if [[ -f /.dockerenv ]] || ! systemd-notify --booted; then
  exit 0
fi

exec -- smbcontrol --configfile=/usr/local/opt/samba/smb.conf "$@"
