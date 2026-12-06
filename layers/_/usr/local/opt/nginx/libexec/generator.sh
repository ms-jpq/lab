#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob

RUN="$1"
WWW="$2"
TMP="$3"

for EXEC in "${0%/*}/../generators"/*; do
  if [[ -x $EXEC ]]; then
    printf -- '%s\0' "$EXEC"
  fi
done | xargs --no-run-if-empty --null -I '%' --max-procs 0 -- env -- '%' "$TMP" "$WWW"

if ! diff --recursive --brief -- "$TMP" "$RUN"; then
  rsync --recursive --perms --delete -- "$TMP/" "$RUN/"
  systemctl try-reload-or-restart -- nginx.service
fi
