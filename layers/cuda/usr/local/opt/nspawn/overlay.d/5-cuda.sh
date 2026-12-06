#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

true && exit

ROOT="$1"

FILES=(
  /etc/apt/sources.list.d/cuda.list
  /etc/apt/sources.list.d/nvidia-container-toolkit.list
  /etc/apt/trusted.gpg.d/cuda.gpg
  /etc/apt/trusted.gpg.d/nvidia-container-toolkit.gpg
)

for FILE in "${FILES[@]}"; do
  cp -v -a -f -- "$FILE" "$ROOT$FILE"
done
