#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

DST="$1"
HASHED="$DST.hash"
CMD=("${@:2}")

DATA="$(< /dev/stdin)"
HASH="$(b3sum --no-names <<< "$DATA")"

if [[ -f $DST ]] && [[ -f $HASHED ]] && [[ $(< "$HASHED") == "$HASH" ]]; then
  exit 0
fi

"${CMD[@]}" <<< "$DATA" | sponge -- "$DST"
printf -- '%s' "$HASH" > "$HASHED"
