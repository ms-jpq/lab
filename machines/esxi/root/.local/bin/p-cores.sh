#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

CPUS="$(lscpu --extended --json)"
JQ=(jq --exit-status)
# intel E cores do not have hyperthreading -> 2 cpus / core
P_CORES="$("${JQ[@]}" '.cpus[].core' <<< "$CPUS" | sort | uniq --repeated | "${JQ[@]}" --slurp)"

read -r -d '' -- FILTER <<- 'JQ' || true
[.cpus[] | select(.core | IN($pcores[])) | .cpu | tonumber] as $cpus |
{
  cores: $pcores | map(tonumber),
  cpus: $cpus,
  threads: [$cpus[] | select(. % 2 == 0)]
}
JQ

"${JQ[@]}" --argjson pcores "$P_CORES" --compact-output "$FILTER" <<< "$CPUS"
