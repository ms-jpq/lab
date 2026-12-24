#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

TTL="$1"
DST="$2"
shift -- 2

if [[ -f $DST ]]; then
  MTIME="$(stat --format=%Y -- "$DST")"
  if ((EPOCHSECONDS - MTIME < TTL)); then
    exec -- cat -- "$DST"
  fi
fi

TMP="$(mktemp -d -- "$DST.XXXXXXXX")"
trap 'rm -rf -- "$TMP"' EXIT
"$@" > "$TMP/output"
mv -f -- "$TMP/output" "$DST"
cat -- "$DST"
