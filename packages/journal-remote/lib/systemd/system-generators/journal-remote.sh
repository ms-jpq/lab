#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

RUN="${1:?}"
WANTS="$RUN/timers.target.wants"
JOURNAL_HOSTS="$(/run/current-system/sw/bin/read-list.sh journal-remote)"
readarray -t -- HOSTS <<< "$JOURNAL_HOSTS"

mkdir -v -p -- "$WANTS"
for NAME in "${HOSTS[@]}"; do
  NAME="${NAME//[[:space:]]/}"
  if [[ -z $NAME ]]; then
    continue
  fi
  NAME="$(systemd-escape -- "$NAME")"
  # TODO: workaround - nixos splits template instances at the first dot
  NAME="${NAME//./\\x2e}"
  ln -v -sTnfr -- /etc/systemd/system/1-journal@.timer "$WANTS/1-journal@$NAME.timer"
done
