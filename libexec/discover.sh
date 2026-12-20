#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."

MACHINE="$1"

if ! [[ -f inventory.json ]]; then
  ./libexec/inventory.sh --action gen --inventory ./inventory.json > /dev/null
fi

if [[ $MACHINE == - ]]; then
  if ! [[ -f .facts/-.env ]]; then
    shopt -u failglob
    sed -E -n -e '/^(ENV|SEC)_/p' -- {packages,layers,machines}/**/examples/*.env > .facts/-.env
  fi
fi

exec ./libexec/facts.sh "$MACHINE" > /dev/null
