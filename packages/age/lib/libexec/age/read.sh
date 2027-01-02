#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

NAME="$1"
exec -- age --decrypt -i /etc/ssh/ssh_host_ed25519_key -- "/etc/local/credentials/$NAME.age"
