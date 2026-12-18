#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

SRC="$1"
DST="$2"
ROOTFS='fs'
ROOT="$DST/$ROOTFS"

FS="$(stat --file-system --format %T -- "$DST")"
case "$FS" in
zfs)
  SOURCE="$(findmnt --noheadings --output source --mountpoint "$SRC")"
  DESTINATION="$(findmnt --noheadings --output source --mountpoint "$DST")"
  LATEST="$(zfs list -t snapshot -H -o name -s createtxg -- "$SOURCE" | tail --lines 1)"
  NAME="$DESTINATION/$ROOTFS"
  zfs clone -o mountpoint="$ROOT" -- "$LATEST" "$NAME"
  ;;
btrfs)
  btrfs subvolume snapshot -- "$SRC" "$ROOT"
  ;;
*)
  cp -v -a -f --reflink=auto -- "$SRC" "$ROOT"
  ;;
esac

cat -- ~/.ssh/authorized_keys ~/.ssh/*.pub > "$ROOT/root/.ssh/authorized_keys"
ssh-keygen -A -f "$ROOT"
