#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

O=()
S=0
A=()

while (($#)); do
  case "$1" in
  --)
    S=1
    ;;
  -*)
    if ((S)); then
      A+=("$1")
    else
      O+=("$1")
    fi
    ;;
  *)
    A+=("$1")
    ;;
  esac
  shift -- 1
done

H="$(realpath -- "$0")"
SHELL=bash exec -- m4 --fatal-warnings --prefix-builtins "${O[@]}" -- "${H%/*}/../share/m4"/*.m4 "${A[@]}"
