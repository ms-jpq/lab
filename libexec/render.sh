#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

EXT="${1:?}"
FILE="${2:?}"
shift -- 2

if [[ ${RECUR:-} == 1 ]]; then
  NAME="${FILE##*/}"
  "${0%/*}/m4.sh" - /dev/stdout "$@" < "$FILE" | sponge -- "${FILE%/*}/${NAME/.$EXT./.}"
  rm -fr -- "$FILE"
else
  find "$FILE" -type l -name '!*' -print0 | while IFS= read -r -d '' LINK; do
    if ! [[ -f $LINK ]]; then
      continue
    fi
    NAME="${LINK##*/}"
    cp -L --remove-destination -- "$LINK" "${LINK%/*}/${NAME#!}"
    rm -fr -- "$LINK"
  done
  find "$FILE" -type f -name "*.$EXT.*" -print0 | RECUR=1 xargs --null --no-run-if-empty --max-procs=0 -I % -- "$0" "$EXT" % "$@"
fi
