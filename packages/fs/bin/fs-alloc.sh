#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

ROOT="$(realpath -- "${1:?}")"
LIB="${ROOT%/*}"

FS="$(stat --file-system --format %T -- "$LIB")"

case "$FS" in
zfs)
  SOURCE="$(findmnt --noheadings --output source --target "$LIB")"
  NAME="${ROOT##"$LIB"/}"
  hr-run.sh zfs create -o mountpoint="$ROOT" -- "$SOURCE/$NAME"
  ;;
btrfs)
  hr-run.sh btrfs subvolume create -- "$ROOT"
  ;;
*)
  hr-run.sh mkdir -v -p -- "$ROOT"
  ;;
esac
