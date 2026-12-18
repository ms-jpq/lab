#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

RUN="${1:?}"
WANTS="$RUN/timers.target.wants"

mkdir -p -- "$WANTS"
for TIMER in zfs-{scrub,trim}-{weekly,monthly}; do
  /run/current-system/sw/bin/read-list.sh "$TIMER" | while read -r POOL; do
    ln -v -sTnfr -- "/etc/systemd/system/$TIMER@.timer" "$WANTS/$TIMER@$POOL.timer"
  done
done
