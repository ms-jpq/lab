#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

SELF="${0%/*}"

export -- SHELL=bash
"$SELF/m4-defs.awk" | m4 --fatal-warnings --prefix-builtins -- - "$SELF"/*.m4 "$@"
