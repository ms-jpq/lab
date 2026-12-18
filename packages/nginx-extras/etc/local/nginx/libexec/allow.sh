#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

{
  printf -- 'export default '
  read-list.sh nginx-allow | jq --raw-input --slurp 'split("\n") | map(select(length > 0))'
} | sponge -- /run/local/nginx/allow.js
