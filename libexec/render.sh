#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

MODE="$1"
LINK_BASE="$2"
FILE="$3"
shift -- 3

if [[ ${RECUR:-} != 1 ]]; then
  FIND=(find "$FILE" '(' -path "$FILE/etc/local/nix/packages" -prune ')' -o)
  XARGS=(xargs --null --no-run-if-empty --max-procs=0 -I % -- bash "$0" "$MODE")
  case "$MODE" in
  deref)
    "${FIND[@]}" -type l -name '!*' -printf '%P\0' | RECUR=1 "${XARGS[@]}" "$LINK_BASE/%" "$FILE/%"
    ;;
  m4 | m8)
    if [[ $MODE == m8 ]]; then
      export -- CREDENTIALS="$FILE/etc/local/nix/packages/machine-${LINK_BASE##*/}/etc/local/credentials"
      mkdir --parents -- "$CREDENTIALS"
    fi
    bash "$0" deref "$LINK_BASE" "$FILE"
    "${FIND[@]}" -type f -name "*.$MODE.*" -print0 | RECUR=1 "${XARGS[@]}" "$LINK_BASE" % "$@"
    ;;
  *)
    set -x
    exit 2
    ;;
  esac
  exit 0
fi

NAME="${FILE##*/}"
OUTPUT="${NAME/.$MODE./.}"
RENDER=(bash "${0%/*}/m4.sh" - /dev/stdout "$@")

case "$MODE" in
deref)
  if ! [[ -f $LINK_BASE ]]; then
    exit 0
  fi
  cp --dereference --remove-destination -- "$LINK_BASE" "${FILE%/*}/${NAME#!}"
  ;;
m4)
  "${RENDER[@]}" < "$FILE" > "${FILE%/*}/$OUTPUT"
  ;;
m8)
  : "${ENV_SSH_PUBKEY:?}"
  DEST="${CREDENTIALS:?}/$OUTPUT"
  CACHE="${1%/*}/.$OUTPUT"
  "${RENDER[@]}" < "$FILE" | {
    if IFS= read -r -d '' DATA; then
      exit 1
    fi
    HASH="$(printf -- '%s\0%s' "$ENV_SSH_PUBKEY" "$DATA" | b3sum --no-names)"
    if [[ -f $CACHE.prev ]] && [[ -f $CACHE.hash ]] && [[ $(< "$CACHE.hash") == "$HASH" ]]; then
      cp -f -- "$CACHE.prev" "$DEST"
    else
      printf -- '%s' "$DATA" | age --encrypt --recipient "$ENV_SSH_PUBKEY" > "$DEST"
      rm -fr -- "$CACHE.hash"
      cp -f -- "$DEST" "$CACHE.prev"
      printf -- '%s' "$HASH" > "$CACHE.hash"
    fi
  }
  ;;
*)
  set -x
  exit 2
  ;;
esac

rm -fr -- "$FILE"
