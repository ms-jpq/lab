#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

MODE="$1"
SRC="$2"
DST="$3"
PUBKEY="$4"
CREDENTIALS="$5"
FACTS="$6"
shift -- 6

WORKERS=(xargs --null --no-run-if-empty --max-args=1 --max-procs=0 -- "$0")
ARGS=("$SRC" "$DST" "$PUBKEY" "$CREDENTIALS" "$FACTS")

case "$MODE" in
render)
  LINKS=(-type l -name '!*')
  TEMPLATES=(-type f -name '*.m4.*')

  find "$DST" '(' "${LINKS[@]}" -or "${TEMPLATES[@]}" ')' -print0 | "${WORKERS[@]}" render-one "${ARGS[@]}"
  find "$DST" "${TEMPLATES[@]}" -delete
  ;;
render-one)
  FILE="$1"
  NAME="${FILE##*/}"
  NAME="${NAME#!}"
  DST="${FILE%/*}/${NAME/.m4./.}"

  if [[ $NAME == *.m4.* ]]; then
    # shellcheck disable=SC2254
    case "$DST" in
    $CREDENTIALS)
      FILTER='p'
      ;;
    *)
      FILTER='/^ENV_/p'
      ;;
    esac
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
  PLAIN_SECRETS=(-type f -path "$CREDENTIALS" -not -name '*.age' -not -name '*.age.hash')
  find "$DST" "${PLAIN_SECRETS[@]}" -print0 | "${WORKERS[@]}" encrypt-one "${ARGS[@]}"
  ;;
encrypt-one)
  FILE="$1"

  age --armor --encrypt --recipient "$PUBKEY" < "$FILE" > "$FILE.age"
  b3sum --no-names < "$FILE" > "$FILE.age.hash"
  rm -f -- "$FILE"
  ;;
*)
  set -x
  exit 2
  ;;
esac
