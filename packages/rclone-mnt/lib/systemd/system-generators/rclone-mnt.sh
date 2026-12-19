#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob

RUN="$1"
WANTS="$RUN/remote-fs.target.wants"

mkdir -p -- "$WANTS"
for ENV in /etc/local/default/*.rclone-mnt.env; do
  BASE="${ENV##*/}"
  STEM="${BASE%.rclone-mnt.env}"
  NAME=$(systemd-escape -- "$STEM")
  ln -sTnf -- /etc/systemd/system/1-rclone-mnt@.service "$WANTS/1-rclone-mnt@$NAME.service"
done
