#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

SRC="$1"
DST="$2"
DIR="${DST%/*}"
RAW='raw'
ROOT="$DST/$RAW"
SIZE='88G'
SEED=''

if [[ -n $SRC ]] && ! [[ -e $SRC ]]; then
  SRC=''
  SEED="${IMAGE:?}"
fi

FS="$(stat --file-system --format %T -- "$DIR")"
case "$FS" in
zfs)
  DESTINATION="$(findmnt --noheadings --output source --target "$DIR")"
  ZVOL="$DESTINATION/$RAW"
  mkdir -v -p -- "$DST"
  if [[ -n $SRC ]]; then
    SOURCE="$(readlink -- "$SRC")"
    SOURCE="${SOURCE#/dev/zvol/}"
    LATEST="$(zfs list -t snapshot -H -o name -- "$SOURCE" | tail --lines 1)"
    zfs clone -- "$LATEST" "$ZVOL"
    zfs set volsize="$SIZE" "$ZVOL"
  else
    zfs create -s -V "$SIZE" -- "$ZVOL"
  fi
  ln -v -sTnf -- "/dev/zvol/$ZVOL" "$ROOT"
  udevadm trigger
  ;;
btrfs)
  if [[ -n $SRC ]]; then
    btrfs subvolume snapshot -- "${SRC%/*}" "$DST"
    qemu-img resize -f raw -- "$ROOT" +"$SIZE"
  else
    btrfs subvolume create -- "$DST"
    qemu-img create -f raw -- "$ROOT" "$SIZE"
  fi
  ;;
*)
  mkdir -v -p -- "$DST"
  if [[ -n $SRC ]]; then
    cp -v -a -f --reflink=auto -- "$SRC" "$ROOT"
    qemu-img resize -f raw -- "$ROOT" +"$SIZE"
  else
    qemu-img create -f raw -- "$ROOT" "$SIZE"
  fi
  ;;
esac

if [[ -n $SEED ]]; then
  if [[ $FS == zfs ]]; then
    udevadm wait -- "/dev/zvol/$ZVOL"
  fi
  qemu-img convert -n -f raw -O raw -- "$SEED" "$ROOT"
fi
