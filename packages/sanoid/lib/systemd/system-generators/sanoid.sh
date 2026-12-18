#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

OUT="${1:?}"

for CONF in /etc/local/sanoid/*/sanoid.conf; do
  if ! [[ -s $CONF ]]; then
    continue
  fi
  DIR="${CONF%/sanoid.conf}"
  UNIT="$(systemd-escape --template 2-sanoid@.timer -- "${DIR##*/}")"
  mkdir -p -- "$OUT/timers.target.wants"
  ln -v -sTnfr -- /run/current-system/sw/lib/systemd/system/2-sanoid@.timer "$OUT/timers.target.wants/$UNIT"
done
