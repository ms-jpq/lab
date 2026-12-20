#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."

MACHINE="$1"

DIR="$PWD/var/bootstrap/$MACHINE"
EXTRA="$DIR/extra"
KEYS="$EXTRA/root/.ssh/authorized_keys"
HARDWARE="$DIR/hardware-configuration.nix"

read -r -d '' -- JQ <<- 'JQ' || true
select(has($name)) | .[$name]
| (.user // "root") + "@" + (.host // $name)
JQ

TARGET="$(jq -er --arg name "$MACHINE" "$JQ" < ./inventory.json)"

if ! IFS= read -r -p "Erase the configured disk on $TARGET (yes/no)? " -- CONFIRM || [[ $CONFIRM != yes ]]; then
  exit 130
fi

mkdir -p -- "${KEYS%/*}"
curl --fail --silent --show-error -- https://github.com/ms-jpq.keys | tee -- "$KEYS" | ssh-keygen -lf -

./libexec/inventory.sh --inventory ./inventory.json --machine "$MACHINE" --action exec <<- 'BASH'
if grep -Fq --line-regexp -e 'ID=ubuntu' -e 'ID="ubuntu"' -- /etc/os-release && ! command -v nix >/dev/null; then
  sudo -- apt-get update
  sudo -- apt-get install --yes -- nix-bin nix-setup-systemd
fi
BASH

INSTALL=(
  ./var/nix/bin/nixos-anywhere
  --flake ".#$MACHINE"
  --target-host "$TARGET"
  --build-on remote
  --copy-host-keys
  --extra-files "$EXTRA"
  --generate-hardware-config nixos-generate-config "$HARDWARE"
  --option nix-path "bootstrap-hardware=$HARDWARE"
  --option pure-eval false
)

GIT_CEILING_DIRECTORIES="$PWD/var" exec -- "${INSTALL[@]}"
