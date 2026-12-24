#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

SWAP="${0%/*}/../../packages/unix/bin/compare-time-swap.sh"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
DST="$TMP/cache"

printf 'one\ntwo\n\n' > "$TMP/expected"
"$SWAP" 60 "$DST" cat "$TMP/expected" > "$TMP/result"
cmp -- "$TMP/expected" "$TMP/result"
"$SWAP" 60 "$DST" false > "$TMP/result"
cmp -- "$TMP/expected" "$TMP/result"

touch -d '60 seconds ago' "$DST"
if "$SWAP" 60 "$DST" sh -c 'echo partial; exit 1' > "$TMP/result"; then
  exit 1
fi
[[ ! -s $TMP/result ]]
cmp -- "$TMP/expected" "$DST"

"$SWAP" 60 "$DST" printf updated > "$TMP/result"
cmp -- "$DST" "$TMP/result"
[[ $(< "$DST") == updated ]]
