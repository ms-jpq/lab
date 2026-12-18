#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

NET=composed

NS="$(docker network ls --format 'json' | jq --raw-output '.Name')"
readarray -t -- NETWORKS <<< "$NS"

for NETWORK in "${NETWORKS[@]}"; do
  if [[ $NETWORK == "$NET" ]]; then
    exit
  fi
done

exec -- docker network create --internal -- "$NET"
