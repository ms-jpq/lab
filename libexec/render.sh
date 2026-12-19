#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

MODE="$1"
LINK_BASE="$2"
FILE="$3"
shift -- 3

FIND=(find "$FILE" '(' -path "$FILE/etc/local/nix/packages" -prune ')' -o)

case "$MODE" in
deref)
  if [[ ${RECUR:-} == 1 ]]; then
    if [[ -f $LINK_BASE ]]; then
      NAME="${FILE##*/}"
      cp --dereference --remove-destination -- "$LINK_BASE" "${FILE%/*}/${NAME#!}"
      rm -fr -- "$FILE"
    fi
  else
    "${FIND[@]}" -type l -name '!*' -printf '%P\0' | RECUR=1 xargs --null --no-run-if-empty --max-procs=0 -I % -- bash "$0" deref "$LINK_BASE/%" "$FILE/%"
  fi
  ;;
m4 | m8)
  if [[ ${RECUR:-} == 1 ]]; then
    NAME="${FILE##*/}"
    DEST="${FILE%/*}/${NAME/.$MODE./.}"
    RENDER=(bash "${0%/*}/m4.sh" - /dev/stdout "$@")

    if [[ $MODE == m4 ]]; then
      "${RENDER[@]}" < "$FILE" > "$DEST"
    else
      : "${ENV_SSH_PUBKEY:?}"

      DEST="${CREDENTIALS:?}/${DEST##*/}"
      CACHE="${1%/*}/.${DEST##*/}"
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
    fi
    rm -fr -- "$FILE"
  else
    if [[ $MODE == m8 ]]; then
      export -- CREDENTIALS="$FILE/etc/local/nix/packages/machine-${LINK_BASE##*/}/etc/local/credentials"
      mkdir --parents -- "$CREDENTIALS"
    fi
    bash "$0" deref "$LINK_BASE" "$FILE"
    "${FIND[@]}" -type f -name "*.$MODE.*" -print0 | RECUR=1 xargs --null --no-run-if-empty --max-procs=0 -I % -- bash "$0" "$MODE" "$LINK_BASE" % "$@"
  fi
  ;;
*)
  set -x
  exit 2
  ;;
esac
