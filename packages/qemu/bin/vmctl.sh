#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

RUN='/run/local/qemu'

ACTION="$1"
MACHINE="$2"
shift -- 2

case "$ACTION" in
ssh)
  NAME="$(systemd-escape -- "$MACHINE")"
  CID="$(/run/current-system/sw/lib/libexec/qemu/vsock-cid.sh "$NAME")"
  exec -- ssh -- "root@vsock/$CID" "$@"
  ;;
console)
  SOCK='con'
  ;;
monitor)
  SOCK='mon'
  ;;
qmp)
  SOCK='qmp'
  ;;
*)
  set -x
  exit 2
  ;;
esac

SOCKET="$RUN/$MACHINE/$SOCK.sock"
if (($#)); then
  exec -- nc -U -- "$SOCKET" <<< "$*"
else
  exec -- rlwrap -- nc -U -- "$SOCKET"
fi
