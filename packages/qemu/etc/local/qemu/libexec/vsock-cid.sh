#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

HASH="$(sha256sum <<< "${1:?}")"
MIN_CID=3
MAX_CID=$((2 ** 32 - 2))
CID="$((MIN_CID + 16#${HASH:0:8} % (MAX_CID - MIN_CID + 1)))"

tee -- <<< "$CID"
