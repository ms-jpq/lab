#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

PREFIX='/var/lib/docker'
mkdir -v -p -- "$PREFIX"
SWAP="$PREFIX/swapfile"
fallocate --length 6G -- "$SWAP"
chmod -- 600 "$SWAP"
mkswap -- "$SWAP"
