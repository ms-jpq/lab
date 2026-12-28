#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

RUN="${1:?}"
WANTS="$RUN/local-fs.target.wants"
TIMERS="$RUN/timers.target.wants"
BTRFS_MNTS="$(/run/current-system/sw/bin/read-list.sh btrfs)"
readarray -t -- MOUNTS <<< "$BTRFS_MNTS"

mkdir -v -p -- "$WANTS" "$TIMERS"
for MOUNT in "${MOUNTS[@]}"; do
  MOUNT="${MOUNT//[[:space:]]/''}"
  if [[ -z $MOUNT ]]; then
    continue
  fi
  LABEL="${MOUNT%%':'*}"
  DIR="$(systemd-escape --path -- "${MOUNT#*':'}")"
  MNT="$RUN/$DIR.mount"
  AUTO="$DIR.automount"
  LABEL="$LABEL" envsubst < /etc/local/btrfs/btrfs.mount | install -m 0644 -T -- /dev/stdin "$MNT"
  install -m 0644 -T -- /etc/local/btrfs/btrfs.automount "$RUN/$AUTO"
  ln -v -sTnfr -- "$RUN/$AUTO" "$WANTS/$AUTO"
  ln -v -sTnfr -- /etc/systemd/system/btrfs-scrub@.timer "$TIMERS/btrfs-scrub@$DIR.timer"
done
