#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob dotglob

SOURCE="$1"
DST="$2"

if ! [[ -f /etc/local/default/shares.smb.conf ]]; then
  : > "$DST"
  exit 0
fi

USERNAME="$(id --name --user -- 1000)"

# shellcheck disable=SC2016
CONF="$(cat -- /dev/null "$SOURCE"/*.conf | USERNAME="$USERNAME" envsubst '$USERNAME')"

testparm -s -- /dev/stdin <<< "$CONF" > /dev/null
sponge -- "$DST" <<< "$CONF"
