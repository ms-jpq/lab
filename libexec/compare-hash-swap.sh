#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

CACHE_DIR="$1"
DST="$2"
ENCRYPT_CMD=("${@:3}")

CACHED_OUTPUT="$CACHE_DIR/${DST##*/}"
HASHED="$CACHED_OUTPUT.hash"

DATA="$(< /dev/stdin)"
HASH="$(b3sum --no-names <<< "$DATA")"

if ! [[ -f $CACHED_OUTPUT ]] || ! [[ -f $HASHED ]] || [[ $(< "$HASHED") != "$HASH" ]]; then
  ENCODED="$("${ENCRYPT_CMD[@]}" <<< "$DATA")"
  printf -- '%s' "$ENCODED" > "$CACHED_OUTPUT"
  printf -- '%s' "$HASH" > "$HASHED"
fi

if ! [[ $CACHED_OUTPUT -ef $DST ]]; then
  cp -f -- "$CACHED_OUTPUT" "$DST"
fi
