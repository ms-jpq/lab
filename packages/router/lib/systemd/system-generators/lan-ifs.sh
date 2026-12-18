#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

RUN="$1"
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
  /usr/local/libexec/m4.sh -D"$PREV" -- /etc/local/router/1-ip-alloc.m4@.service > "$OVERRIDE"
  chmod g+r,o+r -- "$OVERRIDE"
  ln -v -sTnfr -- /etc/systemd/system/1-lan@.service "$WANTS/1-lan@$NAME.service"
  SEEN+=("$NAME")
done
