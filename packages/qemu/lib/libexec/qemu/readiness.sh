#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

DIR=/run/local/qemu

# TODO: remove this when we have systemd-vmspawn
if [[ $1 == receive ]]; then
  : "${REMOTE_ADDR:?}"

  FIFO="$DIR/readiness-$REMOTE_ADDR"
  if [[ -p $FIFO ]] && grep -Fxq 'READY=1'; then
    printf -- '%s\n' 'READY=1' > "$FIFO"
  fi
  exit 0
fi

CID="$("${0%/*}/vsock-cid.sh" "$2")"
FIFO="$DIR/readiness-vsock:$CID"
case "$1" in
prepare)
  rm -f -- "$FIFO"
  mkfifo -m 600 -- "$FIFO"
  ;;
wait)
  grep -F -x 'READY=1' < "$FIFO"
  rm -fr -- "$FIFO"
  ;;
cleanup)
  rm -fr -- "$FIFO"
  ;;
*)
  exit 2
  ;;
esac
