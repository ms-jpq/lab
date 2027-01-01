#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

NAME='local.pem'
KEY="$(x509.sh --mode intermediate --name "$1" --out-cert local.crt)"
printf -- '%s\n' "$(< local.crt)" "$KEY" | systemd-creds encrypt --name="$NAME" - "$NAME.cred"
