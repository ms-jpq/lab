#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob

SRC="${1:?}"
DST="${2:?}"
ROOT="$DST/fs"

FS="$(stat --file-system --format %T -- "$DST")"
case "$FS" in
zfs)
  SOURCE="$(findmnt --noheadings --output source --mountpoint "$SRC")"
  LATEST="$(zfs list -t snapshot -H -o name -s createtxg -- "$SOURCE" | tail --lines 1)"
  DESTINATION="$(findmnt --noheadings --output source --mountpoint "$DST")"
  zfs clone -o mountpoint="$ROOT" -- "$LATEST" "$DESTINATION/fs"
  ;;
btrfs)
  btrfs subvolume snapshot -- "$SRC" "$ROOT"
  ;;
*)
  cp -a --reflink=auto -- "$SRC" "$ROOT"
  ;;
esac

install -d -m 0700 -- "$ROOT/root/.ssh"
KEYS=(~/.ssh/*.pub)
if [[ -f ~/.ssh/authorized_keys ]]; then
  KEYS+=(~/.ssh/authorized_keys)
fi
cat -- /dev/null "${KEYS[@]}" > "$ROOT/root/.ssh/authorized_keys"
