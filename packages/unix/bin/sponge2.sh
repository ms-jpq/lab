#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

DST="$1"
shift -- 1

if [[ $DST == ?*/* ]]; then
  mkdir -p -- "${DST%/*}"
fi
TMP="$(mktemp -d -- "$DST.XXXXXXXX")"
trap 'rm -rf -- "$TMP"' EXIT

"$@" > "$TMP/output"
if [[ -f $DST ]]; then
  chmod --reference="$DST" -- "$TMP/output"
fi
mv -fT -- "$TMP/output" "$DST"
