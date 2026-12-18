#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

if [[ -z ${MAINPID:-} ]]; then
  exit
fi

if ! timeout "$@"; then
  CODE="$?"
  if ((CODE == 124)); then
    exit 0
  else
    exit "$CODE"
  fi
fi
