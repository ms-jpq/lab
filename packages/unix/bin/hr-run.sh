#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

printf -- '%s\n' "${*@Q}"
hr.sh '>'
"$@"
hr.sh '<'
