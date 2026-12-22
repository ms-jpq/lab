#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit
shopt -u failglob dotglob

RUN="$1"
LOCAL="$RUN/local-fs.target.wants"
REMOTE="$RUN/remote-fs.target.wants"

mkdir -v -p -- "$LOCAL" "$REMOTE"
for MOUNT in /etc/systemd/system/*.mount; do
  if ! [[ -f $MOUNT ]]; then
    continue
  fi
  NAME="${MOUNT##*/}"
  NAME="${NAME%.mount}"
  AUTO="$NAME.automount"
  if [[ $AUTO == sys-*.automount ]] || [[ -e /etc/systemd/system/$AUTO ]]; then
    continue
  fi
  cp -v -f -- /etc/local/automount/mount.automount "$RUN/$AUTO"
  chmod g+r,o+r -- "$RUN/$AUTO"

  if grep -E -e '^Type\s*=\s*nfs' -e '_netdev' -- "$MOUNT"; then
    WANTS="$REMOTE"
  else
    WANTS="$LOCAL"
  fi

  ln -v -sTnfr -- "$RUN/$AUTO" "$WANTS/$AUTO"
done
