#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

RUN="$1"
WANTS="$RUN/multi-user.target.wants"

mkdir -p -- "$WANTS"
/run/current-system/sw/bin/read-list.sh zfs | while IFS=: read -r DATASET DIR; do
  NAME="$(systemd-escape --path -- "$DIR")"
  UNLOCK="$(systemd-escape --template=1-zfs-unlock@.service -- "$DATASET")"
  DATASET="$DATASET" UNLOCK="$UNLOCK" envsubst < /etc/local/zfs/zfs.mount > "$RUN/$NAME.mount"
  ln -v -sTnfr -- /etc/local/zfs/zfs.automount "$RUN/$NAME.automount"
  ln -v -sTnfr -- "$RUN/$NAME.automount" "$WANTS/$NAME.automount"
done
