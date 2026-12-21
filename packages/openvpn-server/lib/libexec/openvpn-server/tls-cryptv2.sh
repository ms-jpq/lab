#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

NAME='tls-crypt-v2-server.key'
CRED="$(openvpn --genkey tls-crypt-v2-server | systemd-creds encrypt --name="$NAME" - -)"
printf -- '%s\n' "$CRED" | sponge -- "$NAME.cred"
