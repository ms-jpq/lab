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

hr-run.sh zfs list -o name,mountpoint,volsize,available,usedbydataset,used
hr-run.sh zpool status -v -s -t -i -T d
hr-run.sh zfs list -t snapshot -o name,creation,used | awk '$NF != "0B" { print }'
