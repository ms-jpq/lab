#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

SELF="$(realpath -- "$0")"
BASE="${SELF%/*}"

exec -- env -- PYTHONPATH="${BASE%/*}" PYTHONSAFEPATH= python3 -m media "$@"
