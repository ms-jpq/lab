#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

CLUSTER="$1"
shift -- 1
HOST="/run/local/postgresql/$CLUSTER"

exec -- psql --host "$HOST" --username postgres "$@"
