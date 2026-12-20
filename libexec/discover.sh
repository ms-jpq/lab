#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."

MACHINE="$1"
DIR="var/tmp/machines/$MACHINE"

if ! [[ -f inventory.json ]]; then
  ./libexec/inventory.sh --action gen --inventory ./inventory.json > /dev/null
fi

if [[ $MACHINE == - ]]; then
  if ! [[ -f .facts/-.env ]]; then
    shopt -u failglob
    sed -E -n -e '/^(ENV|SEC)_/p' -- {packages,layers,machines}/**/examples/*.env > .facts/-.env
  fi
fi

LINE="$(./libexec/facts.sh "$MACHINE" | sed -n '/^ENV_HARDWARE_NIX=/p' | tail -n 1)"
# shellcheck source=/dev/null
source -- /dev/stdin <<< "$LINE"
install -d -m 0700 -- "$DIR"
printf -- '%s\n' "${ENV_HARDWARE_NIX:-}" > "$DIR/mach.nix"

shopt -u failglob
for LINK in machines/"$MACHINE"/etc/local/credentials/'!'*.asc; do
  DST="$(realpath -m -- "$LINK")"
  SRC=".facts/$(basename -- "$DST" .asc)"

  if [[ -f $SRC ]] || ! [[ -f $DST ]]; then
    mkdir -p -- "${DST%/*}"
    ./libexec/compare-hash-swap.sh "${DST%/*}" "$DST" gpg --batch --default-recipient-self --armor --encrypt < "$SRC"
  fi
done
