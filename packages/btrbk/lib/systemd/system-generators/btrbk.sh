#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

OUT="${1:?}"

for CONF in /etc/local/btrbk/*.conf; do
  if ! [[ -s $CONF ]]; then
    continue
  fi
  NAME="${CONF##*/}"
  UNIT="$(systemd-escape --template 2-btrbk@.timer -- "${NAME%.conf}")"
  mkdir -p -- "$OUT/timers.target.wants"
  ln -v -sTnfr -- /run/current-system/sw/lib/systemd/system/2-btrbk@.timer "$OUT/timers.target.wants/$UNIT"
done
