#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

ROOT="${1:?}"
shift -- 1

if ! (($#)); then
  exit 1
fi

REAL="$(realpath --canonicalize-missing -- "$ROOT")"
for SAFE in / "$@"; do
  SAFE="$(realpath --canonicalize-missing -- "$SAFE")"
  if [[ "$SAFE/" == "${REAL%/}/"* ]]; then
    exit 1
  fi
done

if [[ -L $ROOT ]]; then
  TARGET="$(readlink -- "$ROOT")"
  case "$TARGET" in
  /dev/zvol/*)
    hr-run.sh zfs destroy -v -r -- "${TARGET#/dev/zvol/}"
    ;;
  *) ;;
  esac
elif [[ -e $ROOT ]]; then
  FS="$(stat --file-system --format %T -- "$ROOT")"
  case "$FS" in
  zfs)
    ZFS="$(findmnt --noheadings --output source --target "$ROOT")"
    MOUNT="$(zfs get -H -o value -- mountpoint "$ZFS")"
    case "$MOUNT" in
    /*) ;;
    *) exit 1 ;;
    esac
    MOUNT="$(realpath --canonicalize-missing -- "$MOUNT")"
    if [[ $MOUNT != "$REAL" ]]; then
      exit 1
    fi
    hr-run.sh zfs destroy -v -r -- "$ZFS"
    ;;
  btrfs)
    hr-run.sh btrfs subvolume delete -- "$ROOT"
    ;;
  *) ;;
  esac
else
  exit 0
fi

hr-run.sh rm -v -fr -- "$ROOT"
