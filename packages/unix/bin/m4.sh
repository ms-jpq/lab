#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

readarray -t -- DEFS

ARGV=()
for D in "${DEFS[@]}"; do
  if [[ -n $D ]]; then
    K="${D%%=*}"
    V="${D#*=}"
    ARGV+=("-D$K=$V")
  fi
done

H="$(realpath -- "$0")"
SHELL=bash exec -- m4 --fatal-warnings --prefix-builtins "${ARGV[@]}" -- "${H%/*}/../share/m4"/*.m4 "$@"
