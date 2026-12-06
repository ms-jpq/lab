#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

grep --invert-match -e '^#' -e '^$' -- /run/systemd/resolve/resolv.conf | sort --unique > /run/local/k3s/resolv.conf
