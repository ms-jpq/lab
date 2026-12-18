#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

if ! [[ -t 1 ]]; then
  exec <&3 >&3
fi

tee -- <<- 'EOF'
HTTP/1.0 200 OK
Content-Type: text/plain; charset=utf-8

EOF

NAME="${0##*/}"

if [[ $NAME == "docker.sh" ]]; then
  hr-run.sh systemctl --no-pager --full --lines 0 status -- docker.slice
fi

NAME="${NAME%.sh}"

hr-run.sh "$NAME" image ls --all
hr-run.sh "$NAME" network ls
hr-run.sh "$NAME" ps --all
hr-run.sh "$NAME" volume ls
