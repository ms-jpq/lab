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
  exec -- ssh ${KEY:+-i "$KEY"} -- "root@$ADDRESS" "$@"
  ;;
monitor)
  SOCKET="$RUN/$MACHINE/mon.sock"
  ;;
*)
  set -x
  exit 2
  ;;
esac

if (($#)); then
  exec -- nc -U -- "$SOCKET" <<< "$*"
else
  exec -- rlwrap -- nc -U -- "$SOCKET"
fi
