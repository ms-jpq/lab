#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob dotglob

ROOT="$1"
if ! [[ -d $ROOT ]]; then
  exit 0
fi

FS="$(stat --file-system --format %T -- "$ROOT")"
if [[ $FS == zfs ]]; then
  DATASET="$(findmnt --noheadings --output source --target "$ROOT")"
  DATASETS="$(zfs list -H -o name -d 1 -- "$DATASET")"
fi

for DIR in /nix/var/nix/{profiles,gcroots}/2-systemd-nspawn/*; do
  INSTANCE="${DIR##*/}"
  MACHINE="$(systemd-escape --unescape -- "$INSTANCE")"
  if [[ -d $ROOT/$MACHINE ]]; then
    continue
  fi
  if [[ $FS == zfs ]] && grep --fixed-strings --line-regexp --quiet -- "$DATASET/$MACHINE" <<< "$DATASETS"; then
    continue
  fi
  printf -- '%s\0' "$DIR"
done | xargs --null --no-run-if-empty -- rm -fr --one-file-system --
