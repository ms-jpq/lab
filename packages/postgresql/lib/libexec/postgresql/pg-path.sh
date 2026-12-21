#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

CLUSTER="$1"
BIN="$2"
shift -- 2

VERSION="${CLUSTER%%'-'*}"

exec -- "/run/current-system/sw/lib/postgresql/$VERSION/bin/$BIN" "$@"
