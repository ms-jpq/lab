#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

SIZE="$1"
SRC="$2"
DST="$3"
DIR="${DST%/*}"

if [[ -e $DST/raw ]] || [[ -L $DST/raw ]]; then
  exit 0
fi

TMP="$DST/raw.new"

FS="$(stat --file-system --format %T -- "$DIR")"
case "$FS" in
zfs)
  DATASET="$(findmnt --noheadings --output source --mountpoint "$DIR")"
  ZVOL="$DATASET/raw"
  mkdir -p -- "$DST"
  zfs create -s -V "$SIZE" -- "$ZVOL"
  udevadm wait -- "/dev/zvol/$ZVOL"
  ln -v -sTnf -- "/dev/zvol/$ZVOL" "$TMP"
  ;;
*)
  fs-alloc.sh "$DST"
  truncate --size "$SIZE" -- "$TMP"
  ;;
esac

if [[ -n $SRC ]]; then
  mkfs.ext4 -L nixos -d "$SRC" "$TMP"
fi

mv -T -- "$TMP" "$DST/raw"
