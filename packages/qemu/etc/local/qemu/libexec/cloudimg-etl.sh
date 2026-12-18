#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

SRC="$1"
DST="$2"
DIR="${DST%/*}"
BASE="${0%/*}"
LB=/var/lib/local
LIB="$LB/qemu"

SAFE=(
  "$LB"
  "$LIB"
)

FS="$(stat --file-system --format %T -- "$LIB")"

if [[ -z ${UNDER:-} ]]; then
  TARGET="$DST"
  if [[ $FS == btrfs ]]; then
    TARGET="$DIR"
  fi

  fs-dealloc.sh "$TARGET" "${SAFE[@]}"
  rm -v -fr -- "$DIR"
  if ! UNDER=1 "$0" "$@"; then
    fs-dealloc.sh "$TARGET" "${SAFE[@]}"
    exit 1
  else
    exit 0
  fi
fi

ZVOL=''
case "$FS" in
zfs)
  SOURCE="$(findmnt --noheadings --output source --target "$LIB")"
  NAME="${DIR##*/}"
  ZVOL="$SOURCE/$NAME"
  DEVICE="/dev/zvol/$ZVOL"

  zfs create -s -V 10G -- "$ZVOL"
  mkdir -v -p -- "$DIR"
  ln -v -sTnf -- "$DEVICE" "$DST"
  udevadm wait -- "$DEVICE"
  ;;
btrfs)
  btrfs subvolume create -- "$DIR"
  ;;
*)
  mkdir -v -p -- "$DIR"
  ;;
esac

qemu-img convert -f raw -O raw -- "$SRC" "$DST"

for SCRIPT in "$BASE/../overlay.d"/*; do
  if [[ -x $SCRIPT ]]; then
    "$SCRIPT" "$DST"
  fi
done

if [[ -n $ZVOL ]]; then
  zfs snapshot -- "$ZVOL@-"
fi
