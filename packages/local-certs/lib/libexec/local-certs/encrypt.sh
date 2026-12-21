#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

NAME="$1"
KEY="$(local-cert.sh --mode ca --name "$NAME" --out-cert ssl.crt --out-key -)"
printf -- '%s\n' "$(< ssl.crt)" "$KEY" | systemd-creds encrypt --name=ssl.pem - ssl.pem.cred
