#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

PROFILE="$1"
ROOT="${PROFILE%/*}"

cat -- "$ROOT/common.ovpn" "$ROOT/common-client.ovpn" "$PROFILE" | envsubst
