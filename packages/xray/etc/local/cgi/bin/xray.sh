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

hr-run.sh xray api statsquery -server 127.0.0.53:29999
hr-run.sh gojq --yaml-output --exit-status '.client' "${CREDENTIALS_DIRECTORY:?}/xray.json"
