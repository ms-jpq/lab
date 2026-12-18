#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob

SYSTEM="$(realpath -- "${1:?}")"
DST="${2:?}"
ROOT="$DST/fs"
SRC="${DST%/*}/.${SYSTEM##*/}"
FS="$(stat --file-system --format %T -- "$DST")"

{
  flock -- 9
  if ! [[ -d $SRC ]]; then
    fs-alloc.sh "$SRC"
  fi
  if ! [[ -L $SRC/sbin/init ]]; then
    nix-env --store "$SRC" --substituters 'auto?trusted=1' -p "$SRC/nix/var/nix/profiles/system" --set "$SYSTEM"
    mkdir -p -- "$SRC/etc" "$SRC/sbin"
    ln -sTnf -- /nix/var/nix/profiles/system/etc/os-release "$SRC/etc/os-release"
    ln -sTnf -- /nix/var/nix/profiles/system/init "$SRC/sbin/init"
  fi
  if [[ $FS == zfs ]]; then
    SOURCE="$(findmnt --noheadings --output source --mountpoint "$SRC")"
    if ! zfs list -H -t snapshot -- "$SOURCE@nixos" > /dev/null; then
      zfs snapshot -- "$SOURCE@nixos"
    fi
  fi
} 9< "${DST%/*}"

case "$FS" in
zfs)
  DESTINATION="$(findmnt --noheadings --output source --mountpoint "$DST")"
  zfs clone -o mountpoint="$ROOT" -- "$SOURCE@nixos" "$DESTINATION/fs"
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
