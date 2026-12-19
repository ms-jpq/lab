#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

read-list.sh mtls | while read -r NAME PEER REMOTE LOCAL; do
  COMMENT=''
  if [[ -z $LOCAL ]]; then
    COMMENT='#'
  fi

  export -- NAME PEER REMOTE LOCAL COMMENT
  # shellcheck disable=SC2016
  envsubst -- '$NAME $PEER $REMOTE $LOCAL $COMMENT' < /etc/local/mtls/client.template.nginx
done | sponge -- /run/local/nginx/mtls.nginx
