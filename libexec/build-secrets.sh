#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."

for TARGET in mtls-ca "$@"; do
  nix run --impure --no-write-lock-file ".#secrets.$TARGET"
done
