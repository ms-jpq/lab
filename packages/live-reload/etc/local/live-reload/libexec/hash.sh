#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
trap 'exit 255' ERR

SOURCE="${1:?}"
STATE="${2:?}"

SOURCES=("$SOURCE")
if [[ -d $SOURCE.conf ]]; then
  SOURCES+=("$SOURCE.conf")
fi
find -L "${SOURCES[@]}" -name '.*' -prune -o -type f -print0 | LC_ALL=C sort -z | xargs -0 -r -- sha256sum --zero -- | sha256sum > "$STATE/pending"

if [[ -f $STATE/applied ]] && cmp -s -- "$STATE/pending" "$STATE/applied"; then
  exit 1
fi
