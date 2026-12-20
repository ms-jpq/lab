#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

CREDENTIALS=etc/local/credentials

if [[ ${RECUR:-} != 1 ]]; then
  PLAIN=(-path "*/$CREDENTIALS/*" -and -not -name '*.age' -and -not -name '*.age.hash')
  MATCH=(
    '(' -type l -and -name '!*' ')'
    -or '(' -type f -and -name '*.m4.*' ')'
    -or '(' -type f -and "${PLAIN[@]}" ')'
  )
  RECUR=1 find "$1" '(' "${MATCH[@]}" ')' -and -exec bash "$0" "${@:2}" '{}' +
  exit 0
fi

FACTS="$1"
SSH_PUBKEY="$2"
shift -- 2

for FILE in "$@"; do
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
    sed -E -n "$FILTER" -- "$FACTS" | bash "${0%/*}/m4.sh" "$FILE" "$DST" /dev/stdin
    if [[ $DST == *.json.yml ]]; then
      gojq --yaml-input --exit-status '.' "$DST" > "${DST%.yml}"
      rm -f -- "$DST"
      DST="${DST%.yml}"
    fi
  elif [[ -L $FILE ]]; then
    cp --dereference --remove-destination -- "$FILE" "$DST"
  fi

  if [[ $DST == */"$CREDENTIALS"/* ]]; then
    age --armor --encrypt --recipient "$SSH_PUBKEY" < "$DST" > "$DST.age"
    b3sum --no-names < "$DST" > "$DST.age.hash"
    rm -f -- "$DST"
  fi
done

rm -fr -- "$@"
