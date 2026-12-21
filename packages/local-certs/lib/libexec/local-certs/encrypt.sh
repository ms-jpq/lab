#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

NAME='ssl.pem'
KEY="$(local-cert.sh --mode ca --name "$1" --out-cert ssl.crt --out-key -)"
printf -- '%s\n' "$(< ssl.crt)" "$KEY" | systemd-creds encrypt --name="$NAME" - "$NAME.cred"
