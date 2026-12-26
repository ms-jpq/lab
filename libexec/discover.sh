#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."

MACHINE="$1"
DIR="var/machines/$MACHINE"

if ! [[ -f inventory.json ]]; then
  ./libexec/inventory.sh --action gen --inventory ./inventory.json > /dev/null
fi

LINE="$(./libexec/build-facts.sh "$MACHINE" | awk '/^ENV_HARDWARE_NIX=/ { line = $0 } END { print line }')"
# shellcheck source=/dev/null
source -- /dev/stdin <<< "$LINE"
install -d -m 0700 -- "$DIR"
printf -- '%s\n' "${ENV_HARDWARE_NIX:-}" > "$DIR/hardware-configuration.copy.nix"

shopt -u failglob
for LINK in machines/"$MACHINE"/etc/local/credentials/'!'*.asc; do
  TARGET="$(realpath -m --relative-to=.encrypted -- "$LINK")"
  SRC=".facts/${TARGET%%/*}/$(basename -- "$TARGET" .asc)"
  DST=".encrypted/$TARGET"

  if [[ -f $SRC ]] || ! [[ -f $DST ]]; then
    ./libexec/encrypt.sh "$DST" < "$SRC"
  fi
done
