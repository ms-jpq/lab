#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

DST="$1"
DATA="$(< /dev/stdin)"
HASH="$(b3sum --no-names <<< "$DATA")"

if [[ -f $DST ]] && [[ -f $DST.hash ]] && [[ $(< "$DST.hash") == "$HASH" ]]; then
  exit 0
fi

mkdir -p -- "${DST%/*}"
ENCODED="$(sq --batch --quiet encrypt --for-self --signer-self <<< "$DATA")"
printf -- '%s' "$ENCODED" > "$DST"
printf -- '%s' "$HASH" > "$DST.hash"
