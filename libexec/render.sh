#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

CREDENTIALS=etc/local/credentials

if [[ ${RECUR:-} != 1 ]]; then
  PLAIN=(-path "*/$CREDENTIALS/*" -and -not -name '*.age' -and -not -name '*.age.hash')
  MATCH=(
    '(' -type l -and -name '!*' ')'
    -or '(' -type f -and -name '*.m4.*' ')'
    -or '(' -type f -and "${PLAIN[@]}" ')'
  )
  find "$1" '(' "${MATCH[@]}" ')' -print0 | RECUR=1 xargs --null --no-run-if-empty --max-args=1 --max-procs=0 -- "$0" "${@:2}"
  find "$1" -type f -name '*.m4.*' -delete
  exit 0
fi

FACTS="$1"
SSH_PUBKEY="$2"
FILE="$3"

DIR="${FILE%/*}"
NAME="${FILE##*/}"
NAME="${NAME#!}"
DST="$DIR/$NAME"

if [[ $NAME == *.m4.* ]]; then
  DST="$DIR/${NAME/.m4./.}"
  FILTER='/^ENV_/p'
  if [[ $DST == */"$CREDENTIALS"/* ]]; then
    FILTER='p'
  fi
  sed -E -n "$FILTER" -- "$FACTS" | "${0%/*}/m4.sh" "$FILE" "$DST" /dev/stdin
  if [[ $DST == *.json.yml ]]; then
    gojq --yaml-input --exit-status '.' "$DST" > "${DST%.yml}"
    rm -f -- "$DST"
    DST="${DST%.yml}"
  fi
elif [[ -L $FILE ]]; then
  SRC="$FILE"
  if [[ -d $FILE ]]; then
    SRC+=/
  fi
  rsync --recursive --copy-links --perms --chmod=u+w --ignore-times -- "$SRC" "$DST"
fi

if [[ $DST == */"$CREDENTIALS"/* ]]; then
  age --armor --encrypt --recipient "$SSH_PUBKEY" < "$DST" > "$DST.age"
  b3sum --no-names < "$DST" > "$DST.age.hash"
  rm -f -- "$DST"
fi

if [[ -L $FILE ]]; then
  rm -fr -- "$FILE"
fi
