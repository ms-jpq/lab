#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

RUN='/run/local/qemu'

ACTION="$1"
MACHINE="$2"
shift -- 2

case "$ACTION" in
ssh)
  ADDRESS="$(machinectl show -P SSHAddress -- "$MACHINE")"
  KEY="$(machinectl show -P SSHPrivateKeyPath -- "$MACHINE")"
  exec -- ssh -i "$KEY" -- "root@$ADDRESS" "$@"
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
