#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit
shopt -u failglob

RUN="${1:?}"
SOURCE=/etc/local/postgresql/clusters.conf

if ! [[ -f $SOURCE ]]; then
  exit 0
fi

mkdir -p -- "$RUN/multi-user.target.wants"
sed -E -e '/^[[:space:]]*(#|$)/d' -- "$SOURCE" | while read -r CLUSTER || [[ -n $CLUSTER ]]; do
  ln -v -sTnfr -- /etc/systemd/system/postgresql@.service "$RUN/multi-user.target.wants/postgresql@$CLUSTER.service"
done
