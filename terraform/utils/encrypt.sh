#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

DST="$1"
CONTENT="$(jq --exit-status --compact-output '.content')"
CURRENT=''

if [[ -f $DST ]]; then
  CURRENT="$(sq --batch --quiet decrypt -- "$DST" | jq --raw-input --slurp --compact-output '.')"
fi

if [[ $CONTENT == "$CURRENT" ]]; then
  cat -- "$DST"
else
  jq --join-output '.' <<< "$CONTENT" | sq --batch --quiet encrypt --for-self --signer-self
fi | jq --raw-input --slurp '{ciphertext: .}'
