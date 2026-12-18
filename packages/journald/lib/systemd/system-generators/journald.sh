#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

RUN="$1"

CONF=/etc/local/journald/overrides.conf
for I in {0..9} z{0..9}; do
  DROPIN="$RUN/$I-.service.d"
  mkdir -v -p -- "$DROPIN"
  NAME="$DROPIN/0-overrides.conf"
  cp -v -f -- "$CONF" "$NAME"
  chmod g+r,o+r -- "$NAME"
done
