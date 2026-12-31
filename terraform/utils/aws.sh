#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

BASE="${0%/*}/../.."
DECRYPT=("$BASE/var/nix/bin/sq" --batch --quiet decrypt -- "$BASE/.encrypted/terraform/aws.sudo.env.ini.asc")

read -r -d '' -- JQ << 'JQ' || true
  {Version: 1}
  + capture("aws_access_key_id = (?<AccessKeyId>\\S+)")
  + capture("aws_secret_access_key = (?<SecretAccessKey>\\S+)")
JQ

"${DECRYPT[@]}" | "$BASE/var/nix/bin/jq" --exit-status --raw-input --slurp "$JQ"
