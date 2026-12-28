#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

ARGV=("$@")
ACTION="${1:-}"
shift -- 1 || true

# shellcheck disable=SC1090
source -- "${0%/*}/../lib/libexec/${0##*/}"
: "${SERVICE_NAME?}"
: "${LIB?}"
SERVICE_PIN=".#$SERVICE_NAME@.service"
CACHE="/var/cache/local/$LIB/services"
LIB="/var/lib/local/$LIB"

MACHINES=()
SERVICES=()
for MACH in "$@"; do
  MACH="${MACH,,}"
  MACH="${MACH:0:12}"
  MACH="${MACH//[^A-z0-9]/'-'}"
  MACHINES+=("$MACH")
  SERVICES+=("$SERVICE_NAME@$(systemd-escape -- "$MACH").service")
done

SCTL=(hr-run.sh systemctl --no-pager --full --show-types --show-transaction)

case "$ACTION" in
'')
  mkdir -v -p -- "$LIB" >&2
  TREE=(hr-run.sh tree --dirsfirst -F -a)
  case "$0" in
  */nspawnctl.sh)
    "${TREE[@]}" -L 2 -- "$LIB"
    hr-run.sh machinectl list --full --no-pager
    ;;
  *)
    "${TREE[@]}" -L 3 -- "$LIB"
    "${SCTL[@]}" status --lines 0 -- "$SERVICE_NAME@*.service"
    ;;
  esac
  ;;
pin)
  for MACH in "${MACHINES[@]}"; do
    hr-run.sh chmod -v +t -- "$LIB/$MACH"
  done
  ;;
unpin)
  for MACH in "${MACHINES[@]}"; do
    hr-run.sh chmod -v -t -- "$LIB/$MACH"
  done
  ;;
start | restart | stop | kill)
  "${SCTL[@]}" "$ACTION" -- "${SERVICES[@]}"
  ;;
enable)
  for MACH in "${MACHINES[@]}"; do
    hr-run.sh mkdir -v -p -- "$CACHE/$MACH"
    hr-run.sh touch -- "$LIB/$MACH/$SERVICE_PIN" "$CACHE/$MACH/$SERVICE_PIN"
  done
  ;;
disable)
  for MACH in "${MACHINES[@]}"; do
    hr-run.sh rm -v -fr -- "$LIB/$MACH/$SERVICE_PIN" "$CACHE/$MACH"
  done
  ;;
remove)
  "$0" disable "${MACHINES[@]}"
  for MACH in "${MACHINES[@]}"; do
    ROOT="$LIB/$MACH"
    set -x
    if [[ -k $ROOT ]] || [[ -f "$ROOT/.#fs.lck" ]]; then
      exit 1
    fi
    set +x

    ETC_ID="$ROOT/fs/etc/machine-id"
    if [[ -f $ETC_ID ]] && MACH_ID="$(< "$ETC_ID")"; then
      if [[ $MACH_ID =~ ^[0-9a-f]{32}$ ]] && HOST_ID="$(< /etc/machine-id)" && [[ $MACH_ID != "$HOST_ID" ]]; then
        rm -v -fr --one-file-system -- "/var/log/journal/$MACH_ID"
      fi
    fi

    SVC="$SERVICE_NAME@$(systemd-escape -- "$MACH").service"
    fs-dealloc.sh "$ROOT" /var/lib/local /var/lib/local/{nspawn,qemu}
    if systemctl --failed --lines 0 status -- "$SVC" > /dev/null; then
      "${SCTL[@]}" reset-failed -- "$SVC"
    fi
  done
  ;;
*)
  printf -- '%s' '>? '
  printf -- '%q ' "$0" "${ARGV[@]}"
  printf -- '\n'
  exit 2
  ;;
esac
