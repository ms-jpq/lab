#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit
set -o pipefail
shopt -s inherit_errexit

EXT="${1:?}"
FILE="${2:?}"
shift -- 2

if [[ ${RECUR:-} == 1 ]]; then
  NAME="${FILE##*/}"
  m4.sh "$@" -- - < "$FILE" | sponge -- "${FILE%/*}/${NAME/.$EXT./.}"
  rm -fr -- "$FILE"
else
  find "$FILE" -type f -name "*.$EXT.*" -print0 | RECUR=1 xargs --null --no-run-if-empty --max-procs=0 -I % -- "$0" "$EXT" % "$@"
fi
