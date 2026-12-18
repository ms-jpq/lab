#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

BASE="${0%/*}"

set -a
# shellcheck disable=SC1091
source -- "$BASE/.facts/.env"
set +a

NAME="$1"
shift -- 1

exec -- "$BASE/var/nix/bin/tofu" -chdir="$BASE/terraform/$NAME" "$@"
