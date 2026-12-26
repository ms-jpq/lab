#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

RUN="$1"
WANTS="$RUN/multi-user.target.wants"

mkdir -p -- "$WANTS"

shopt -u failglob
for FILE in /etc/local/credentials/*.openvpn-client.age; do
  NAME="${FILE##*/}"
  NAME="$(systemd-escape -- "${NAME%.openvpn-client.age}")"
  UNIT="2-ovpn-client@$NAME.service"
  ln -sTnfr -- /etc/systemd/system/2-ovpn-client@.service "$WANTS/$UNIT"
done
