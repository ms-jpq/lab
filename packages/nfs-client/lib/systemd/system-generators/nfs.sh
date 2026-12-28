#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

RUN="$1"
WANTS="$RUN/remote-fs.target.wants"

NFS_MNTS="$(/run/current-system/sw/bin/read-list.sh nfs-client)"
readarray -t -- MOUNTS <<< "$NFS_MNTS"

mkdir -v -p -- "$WANTS"
for MOUNT in "${MOUNTS[@]}"; do
  MOUNT="${MOUNT//[[:space:]]/}"
  if [[ -z $MOUNT ]]; then
    continue
  fi
  NFS_SERVER="${MOUNT%%':'*}"
  DIR="$(systemd-escape -- "${MOUNT#*':/'}")"
  MNT="$RUN/$DIR.mount"
  AUTO="$DIR.automount"
  NFS_SERVER="$NFS_SERVER" envsubst < /etc/local/nfs-client/nfs.mount | install -m 0644 -T -- /dev/stdin "$MNT"
  install -m 0644 -T -- /etc/local/nfs-client/nfs.automount "$RUN/$AUTO"
  ln -v -sTnf -- "../$AUTO" "$WANTS/$AUTO"
done
