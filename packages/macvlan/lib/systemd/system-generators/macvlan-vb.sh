#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

RUN="${1:?}"
LINKS="$(/run/current-system/sw/bin/read-list.sh macvlan)"
UNITS=()
ARGS=()

while read -r LINK; do
  if [[ -z $LINK ]]; then
    continue
  fi

  UNIT="1-mv-$(systemd-escape -- "$LINK")"
  cp -- /etc/local/macvlan/1-mv@.service "$RUN/$UNIT@.service"

  TAP="m${#UNITS[@]}"
  UNITS+=("$UNIT@$TAP\x2d%i.service")
  ARGS+=(--macvtap "$TAP-%I")
done <<< "$LINKS"

if ((${#UNITS[@]})); then
  export -- MV_UNITS="${UNITS[*]}" MACVTAP_ARGV="${ARGS[*]}"

  for VM in microvm q35; do
    DIR="$RUN/2-qemu-$VM@.service.d"
    mkdir -p -- "$DIR"
    envsubst < /etc/local/macvlan/1-macvlan.conf > "$DIR/1-macvlan.conf"
  done
fi
