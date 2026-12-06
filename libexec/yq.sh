#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

Y2J=(yq --output-format json)
J2Y=(yq --input-format json '(.. | select(tag == "!!str")) style="single" | (.. | select(tag == "!!str" and test("\n"))) style="literal"')

printf -- '%s\n' '---'
"${Y2J[@]}" | jq "$@" | "${J2Y[@]}"
