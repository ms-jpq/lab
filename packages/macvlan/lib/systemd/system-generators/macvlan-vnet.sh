#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

RUN="$1"
LINKS="$(/run/current-system/sw/bin/read-list.sh macvlan)"
UNITS=()
TAPS=()

while read -r LINK; do
  if [[ -z $LINK ]]; then
    continue
  fi

  UNIT="1-mv-$(systemd-escape -- "$LINK")"
  cp -- /etc/local/macvlan/1-mv@.service "$RUN/$UNIT@.service"

  TAP="m${#UNITS[@]}"
  UNITS+=("$UNIT@$TAP\x2d%i.service")
  TAPS+=("$TAP-%I")
done <<< "$LINKS"

if ((${#UNITS[@]})); then
  export -- MV_UNITS="${UNITS[*]}" QEMU_SHIM_MAC_VTAPS="${TAPS[*]}"

  DIR="$RUN/systemd-winspawn@.service.d"
  mkdir -p -- "$DIR"
  envsubst < /etc/local/macvlan/1-macvlan.conf > "$DIR/z-2-macvtap.conf"
fi
