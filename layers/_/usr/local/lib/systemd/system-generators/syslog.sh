#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

RUN="$1"

CONF=/usr/local/opt/syslog/-.service
for I in {0..9}; do
  DROPIN="$RUN/$I-.service.d"
  mkdir -v -p -- "$DROPIN"
  NAME="$DROPIN/-.conf"
  cp -v -f -- "$CONF" "$NAME"
  chmod g+r,o+r -- "$NAME"
  CONF="$NAME"
done
