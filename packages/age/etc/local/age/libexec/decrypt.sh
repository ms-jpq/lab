#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

: "${REMOTE_ADDR:?}"

NAME="${REMOTE_ADDR##*/}"
age --decrypt -i /etc/ssh/ssh_host_ed25519_key -o /tmp/plain -- "/etc/local/credentials/$NAME.enc"
exec -- cat -- /tmp/plain
