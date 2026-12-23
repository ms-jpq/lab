#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

MODE="${1:-}"
CREDENTIALS=etc/local/credentials

case "$MODE" in
all)
  ROOT="$2"
  FACTS="$3"
  SSH_PUBKEY="$4"
  shift -- 4

  WORKERS=(xargs --null --no-run-if-empty --max-args=1 --max-procs=0 -- "$0")
  LINKS=(-type l -name '!*')
  TEMPLATES=(-type f -name '*.m4.*')
  PLAIN=(-type f -path "*/$CREDENTIALS/*" -not -name '*.age' -not -name '*.age.hash')

  find "$ROOT" '(' "${LINKS[@]}" -or "${TEMPLATES[@]}" ')' -print0 | "${WORKERS[@]}" render "$FACTS"
  find "$ROOT" "${TEMPLATES[@]}" -delete
  find "$ROOT" "${PLAIN[@]}" -print0 | "${WORKERS[@]}" encrypt "$SSH_PUBKEY"
  ;;
render)
  FACTS="$2"
  FILE="$3"
  shift -- 3

  NAME="${FILE##*/}"
  NAME="${NAME#!}"
  DST="${FILE%/*}/${NAME/.m4./.}"

  if [[ $NAME == *.m4.* ]]; then
    FILTER='/^ENV_/p'
    if [[ $DST == */"$CREDENTIALS"/* ]]; then
      FILTER='p'
    fi
    sed -E -n "$FILTER" -- "$FACTS" | "${0%/*}/m4.sh" "$FILE" "$DST" /dev/stdin
    if [[ $DST == *.json.yml ]]; then
      gojq --yaml-input --exit-status '.' "$DST" > "${DST%.yml}"
      rm -f -- "$DST"
    fi
  elif [[ -L $FILE ]]; then
    SRC="$FILE"
    if [[ -d $FILE ]]; then
      SRC+=/
    fi
    rsync --recursive --copy-links --perms --chmod=u+w --ignore-times -- "$SRC" "$DST"
  fi

  if [[ -L $FILE ]]; then
    rm -f -- "$FILE"
  fi
  ;;
encrypt)
  SSH_PUBKEY="$2"
  FILE="$3"
  shift -- 3

  age --armor --encrypt --recipient "$SSH_PUBKEY" < "$FILE" > "$FILE.age"
  b3sum --no-names < "$FILE" > "$FILE.age.hash"
  rm -f -- "$FILE"
  ;;
*)
  set -x
  exit 2
  ;;
esac
