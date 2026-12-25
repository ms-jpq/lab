#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

SELF="$(realpath -- "$0")"
SHARE="${SELF%/*}/../share"

export -- SHELL=bash
"$SHARE/libexec/m4-defs.awk" | m4 --fatal-warnings --prefix-builtins -- - "$SHARE/m4/"*.m4 "$@"
