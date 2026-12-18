#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

RUN="${1:?}"

mkdir -p -- "$RUN/multi-user.target.wants"
/run/current-system/sw/bin/read-list.sh postgresql | while read -r CLUSTER; do
  ln -v -sTnfr -- /etc/systemd/system/1-postgresql@.service "$RUN/multi-user.target.wants/1-postgresql@$CLUSTER.service"
done
