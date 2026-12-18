#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

# https://github.com/ddclient/ddclient/blob/main/ddclient.in#L275
exec -- curl --fail --location --no-progress-meter -6 -- https://api64.ipify.org
