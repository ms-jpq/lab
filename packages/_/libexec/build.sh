#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

cd -- "$1/etc"

declare -A DEST=(
  ["systemd/system"]=_/lib/systemd/
  ["systemd/user"]=_/lib/systemd/
  ["tmpfiles.d"]=_/lib/
  ["udev/rules.d"]=_/lib/udev/
  ["local/default/allow.js"]=nginx-extras/etc/local/default/
)

for SRC in "${!DEST[@]}"; do
  if [[ -e $SRC ]]; then
    rsync --mkpath --recursive --links --perms --chmod=u+w -- "$SRC" "local/nix/packages/${DEST[$SRC]}"
    rm -fr -- "$SRC"
  fi
done
