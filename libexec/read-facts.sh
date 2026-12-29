#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

BASE="$1"

if [[ -s $BASE.json ]]; then
  jq --raw-output 'to_entries[] | "\(.key)=\(.value | if type == "array" then join(",") else . end)"' < "$BASE.json"
fi
if [[ -s $BASE.local.env ]]; then
  awk '/^ENV_/' < "$BASE.local.env"
fi
if [[ -s $BASE.env ]]; then
  awk '/^SEC_/' < "$BASE.env"
fi
if [[ -s $BASE.passwd ]]; then
  printf -- 'SEC_LDAP_PASSWD='
  paste --serial --delimiters=, -- "$BASE.passwd"
fi
