#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

DATASET="$1"
/run/current-system/sw/lib/libexec/age/decrypt.sh zfs.key | zfs load-key -L prompt "$DATASET"
