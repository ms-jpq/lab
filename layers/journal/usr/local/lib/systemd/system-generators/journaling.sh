#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob

RUN="$1"
WANTS="$RUN/timers.target.wants"

# shellcheck disable=SC1091
source -- /usr/local/etc/default/journal.env

: "${JOURNAL_HOSTS?}"
readarray -t -d ',' -- HOSTS <<< "$JOURNAL_HOSTS"

mkdir -v -p -- "$WANTS"
for NAME in "${HOSTS[@]}"; do
  NAME="$(systemd-escape -- "${NAME//[[:space:]]/''}")"
  ln -v -sTnf -- /usr/local/lib/systemd/system/1-journal@.timer "$WANTS/1-journal@$NAME.timer"
done
