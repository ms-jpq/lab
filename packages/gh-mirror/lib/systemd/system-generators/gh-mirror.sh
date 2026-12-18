#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob dotglob

RUN="${1:?}"
WANTS="$RUN/timers.target.wants"

mkdir -p -- "$WANTS"
for ENV in /etc/local/default/*.gh-mirror.env; do
  BASE="${ENV##*/}"
  STEM="${BASE%.gh-mirror.env}"
  NAME="$(systemd-escape -- "$STEM")"
  ln -v -sTnfr -- /etc/systemd/system/1-gh-mirror@.timer "$WANTS/1-gh-mirror@$NAME.timer"
done
