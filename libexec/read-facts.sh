#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

BASE="$1"

read -r -d '' -- JQ << 'JQ' || true
to_entries[]
| select(.key | test("^(ENV|SEC)_"))
| "\(.key)=\(.value | if type == "array" then join(",") else . end)"
JQ

for FILE in "$BASE.json" "$BASE.local.json"; do
  if [[ -s $FILE ]]; then
    jq --raw-output "$JQ" < "$FILE"
  fi
done

if [[ -s $BASE.env ]]; then
  awk '/^SEC_/' < "$BASE.env"
fi
if [[ -s $BASE.local.env.asc ]]; then
  sq --batch --quiet decrypt -- "$BASE.local.env.asc" | awk '/^SEC_/'
fi
if [[ -s $BASE.passwd ]]; then
  printf -- 'SEC_LDAP_PASSWD='
  paste --serial --delimiters=, -- "$BASE.passwd"
fi
