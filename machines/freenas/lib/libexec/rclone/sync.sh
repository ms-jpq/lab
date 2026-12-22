#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

CACHE_DIRECTORY='/var/cache/local/rclone'
export -- RCLONE_TRANSFERS=8

ARGV=(
  rclone.sh sync
  -v
  --dscp LE
  --human-readable
  --exclude-if-present .noclone
  --order-by 'size,mixed'
  --cache-dir "$CACHE_DIRECTORY/cache"
  --temp-dir "$CACHE_DIRECTORY/temp"
  --exclude-if-present .noclone
  --create-empty-src-dirs
  --exclude '.Trash-0/*'
  --
  /home/mnt
  jotta-crypt:
)

if [[ -z ${INVOCATION_ID:-} ]]; then
  ARGV+=(--dry-run)
fi

exec -- "${ARGV[@]}"
