#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

SRC="$1"
DST="$2"
ENV="$3"
shift -- 3

readarray -t -- DEFS < "$ENV"

ACC=()
for D in "${DEFS[@]}"; do
  if [[ -n $D ]]; then
    V="${D#*=}"
    if [[ $V == \'*\' ]]; then
      V="${V#\'}"
      V="${V%\'}"
    fi
    ACC+=("-D${D%%=*}=$V")
  fi
done

exec -- "${0%/*}/../packages/unix/bin/m4.sh" "${ACC[@]}" "$@" -- "$SRC" > "$DST"
