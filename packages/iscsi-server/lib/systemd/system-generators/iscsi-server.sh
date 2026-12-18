#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

OUT="${1:?}"

if [[ -f /etc/target/saveconfig.json ]]; then
  HASH="$(sha256sum -- /etc/target/saveconfig.json)"
  HASH="${HASH%% *}"
  mkdir -p -- "$OUT/multi-user.target.wants"
  ln -v -sTnfr -- /etc/systemd/system/3-iscsi-target@.service "$OUT/multi-user.target.wants/3-iscsi-target@$HASH.service"
fi
