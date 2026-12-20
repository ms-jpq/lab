#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

if [[ ${RECUR:-} != 1 ]]; then
  RECUR=1 find "$1" '(' -type l -name '!*' -o -type f -name '*.m[48].*' ')' -exec bash "$0" "${@:2}" '{}' +
  exit 0
fi

CACHE="$1"
FACTS="$2"
SSH_PUBKEY="$3"
shift -- 3

for FILE in "$@"; do
  DIR="${FILE%/*}"
  NAME="${FILE##*/}"
  NAME="${NAME#!}"
  M4=(bash "${0%/*}/m4.sh" "$FILE" /dev/stdout)

  case "$NAME" in
  *.m4.*)
    sed -n '/^ENV_/p' -- "$FACTS" | "${M4[@]}" /dev/stdin > "$DIR/${NAME/.m4./.}"
    ;;
  *.m8.*)
    NAME="${NAME/.m8./.}"
    "${M4[@]}" "$FACTS" | bash "${0%/*}/compare-hash-swap.sh" "$CACHE" "$DIR/${NAME%.age}.age" age --armor --encrypt --recipient "$SSH_PUBKEY"
    ;;
  *)
    cp --dereference --remove-destination -- "$FILE" "$DIR/$NAME"
    ;;
  esac
done

rm -f -- "$@"
