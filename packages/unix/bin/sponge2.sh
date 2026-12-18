#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

DST="$1"
shift -- 1

mkdir -v --parents -- "${DST%/*}"
"$@" | sponge -- "$DST"
