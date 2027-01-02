#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

: "${REMOTE_ADDR:?}"

NAME="${REMOTE_ADDR##*/}"
CREDENTIAL="$("${0%/*}/decrypt.sh" "$NAME" | systemd-creds encrypt --with-key=host --name="$NAME" -- - -)"
printf -- '%s\n' "$CREDENTIAL"
