#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."

MACHINE="$1"
DIR="var/machines/$MACHINE"

if ! [[ -f inventory.json ]]; then
  ./libexec/inventory.sh --action gen --inventory ./inventory.json > /dev/null
fi

if [[ $MACHINE == - ]]; then
  shopt -u failglob
  EXAMPLES=({packages,machines}/**/examples/*.env)
  jq --raw-input --null-input '[inputs | capture("^(?<key>ENV_[^=]+)=(?<value>.*)$")] | from_entries' -- "${EXAMPLES[@]}" > .facts/-.json
  sed -E -n -e '/^SEC_/p' -- "${EXAMPLES[@]}" > .facts/-.env
  CLUSTER="$(jq -er '.ENV_K3S_CLUSTER' .facts/-.json)"
  ./var/nix/bin/flux-sops "$CLUSTER"
fi

LINE="$(./libexec/build-facts.sh "$MACHINE" | sed -E -n '/^ENV_HARDWARE_NIX=/p' | tail -n 1)"
# shellcheck source=/dev/null
source -- /dev/stdin <<< "$LINE"
install -d -m 0700 -- "$DIR"
if [[ $MACHINE == - ]]; then
  cp -- machines/-/hardware.nix "$DIR/hardware-configuration.copy.nix"
else
  printf -- '%s\n' "${ENV_HARDWARE_NIX:-}" > "$DIR/hardware-configuration.copy.nix"
fi

shopt -u failglob
for LINK in machines/"$MACHINE"/etc/local/credentials/'!'*.asc; do
  DST="$(realpath -m -- "$LINK")"
  SRC=".facts/$(basename -- "$DST" .asc)"

  if [[ -f $SRC ]] || ! [[ -f $DST ]]; then
    mkdir -p -- "${DST%/*}"
    ./libexec/compare-hash-swap.sh "${DST%/*}" "$DST" gpg --batch --default-recipient-self --armor --encrypt < "$SRC"
  fi
done
