#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

LONG_OPTS='mode:,src:,dst:,pubkey:,credentials:,facts:'
GO="$(getopt --options='' --longoptions="$LONG_OPTS" --name="$0" -- "$@")"
eval -- set -- "$GO"

while (($#)); do
  case "$1" in
  --)
    shift -- 1
    break
    ;;
  --mode)
    MODE="$2"
    ;;
  --src)
    SRC="$2"
    ;;
  --dst)
    DST="$2"
    ;;
  --pubkey)
    PUBKEY="$2"
    ;;
  --credentials)
    CREDENTIALS="$2"
    ;;
  --facts)
    FACTS="$2"
    ;;
  *)
    set -x
    exit 2
    ;;
  esac
  shift -- 2
done

WORKERS=(xargs --null --no-run-if-empty --max-args=1 --max-procs=0 -- "$0")
ARGS=(--src "$SRC" --dst "$DST" --pubkey "$PUBKEY" --credentials "$CREDENTIALS" --facts "$FACTS")

case "$MODE" in
render)
  LINKS=(-type l -name '!*')
  TEMPLATES=(-type f -name '*.m4.*')

  find "$DST" '(' "${LINKS[@]}" -or "${TEMPLATES[@]}" ')' -print0 | "${WORKERS[@]}" --mode render-one "${ARGS[@]}" --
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
    sed -E -n "$FILTER" -- "$FACTS" | "${0%/*}/../packages/unix/lib/libexec/m4/m4.sh" "$FILE" > "$DST"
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
  find "$DST" "${PLAIN_SECRETS[@]}" -print0 | "${WORKERS[@]}" --mode encrypt-one "${ARGS[@]}" --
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
