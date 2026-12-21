#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

RUN="$1"
WANTS="$RUN/multi-user.target.wants"

mkdir -p -- "$WANTS"

/run/current-system/sw/bin/read-list.sh openvpn-client | while IFS=@ read -r SERVER REMOTE; do
  IFACE="${SERVER%%.*}"
  NAME="$(systemd-escape -- "$IFACE")"
  UNIT="2-ovpn-client@$NAME.service"
  PROFILE="$RUN/$UNIT.d"

  mkdir -p -- "$PROFILE"
  SERVER="$SERVER" REMOTE="$REMOTE" envsubst < /etc/local/openvpn-client/2-overrides.conf > "$PROFILE/z-2-overrides.conf"
  ln -sTnfr -- /etc/systemd/system/2-ovpn-client@.service "$WANTS/$UNIT"
done
