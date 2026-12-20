#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

drain_request() {
  while read -t 0 && IFS= read -r -t 1; do
    :
  done <&3
}

trap drain_request EXIT
"$@"
