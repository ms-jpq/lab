#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

RUN="$1"
M4=/run/current-system/sw/lib/libexec/m4/m4.sh
WANTS="$RUN/multi-user.target.wants"

LAN_IFS="$(/run/current-system/sw/bin/read-list.sh lan | sort --unique)"

readarray -t -- INTERFACES <<< "$LAN_IFS"
SEEN=()

mkdir -v -p -- "$WANTS"
for NAME in "${INTERFACES[@]}"; do
  if [[ -z $NAME ]]; then
    continue
  fi
  NAME="$(systemd-escape -- "${NAME//[[:space:]]/''}")"
  ALLOCD="$RUN/1-ip-alloc@$NAME.service.d"
  mkdir -v -p -- "$ALLOCD"

  IFS=','
  PREV="ENV_IFS=${SEEN[*]}"
  unset -- IFS
  OVERRIDE="$ALLOCD/0-overrides.conf"
  "$M4" /etc/local/router/1-ip-alloc.m4@.service <<< "$PREV" | install -m 0644 -T -- /dev/stdin "$OVERRIDE"
  ln -v -sTnfr -- /etc/systemd/system/1-lan@.service "$WANTS/1-lan@$NAME.service"
  SEEN+=("$NAME")
done
