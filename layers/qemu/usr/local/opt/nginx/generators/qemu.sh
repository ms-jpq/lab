#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob

RUN="$1"
WWW="$2"
VNC='/run/local/vnc/'

HREFS=()
SOCKS=()

for SOCK in "$VNC"*.sock; do
  BASE="${SOCK#"$VNC"}"
  MACH="${BASE%.sock}"
  BASE="qemu/$MACH"
  PARAMS="path=/$BASE/websocketify&reconnect=1&reconnect_delay=200&scale=1"
  HREFS+=("qemu/vnc_lite.html?$PARAMS#$MACH")
  SOCKS+=("$BASE:$SOCK")
done

IFS=','
/usr/local/libexec/m4.sh -D"ENV_HOST=$HOSTNAME" -D"ENV_HREFS=${HREFS[*]}" "${0%/*}/qemu.html" | sponge -- "$WWW/vm.html"
/usr/local/libexec/m4.sh -D"ENV_SOCKS=${SOCKS[*]}" /usr/local/opt/qemu/location.nginx > "$RUN/server.d/qemu.nginx"
unset -- IFS
