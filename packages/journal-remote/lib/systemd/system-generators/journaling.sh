#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

RUN="${1:?}"
WANTS="$RUN/timers.target.wants"
SOURCE=/etc/local/journal-remote/hosts.env

if ! [[ -f $SOURCE ]]; then
  exit 0
fi

# shellcheck source=/dev/null
source -- "$SOURCE"

: "${JOURNAL_HOSTS?}"
readarray -t -d ',' -- HOSTS <<< "$JOURNAL_HOSTS"

mkdir -v -p -- "$WANTS"
for NAME in "${HOSTS[@]}"; do
  NAME="${NAME//[[:space:]]/}"
  if [[ -z $NAME ]]; then
    continue
  fi
  NAME="$(systemd-escape -- "$NAME")"
  ln -v -sTnfr -- /etc/systemd/system/1-journal@.timer "$WANTS/1-journal@$NAME.timer"
done
