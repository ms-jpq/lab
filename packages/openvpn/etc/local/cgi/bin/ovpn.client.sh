#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

if ! [[ -t 1 ]]; then
  exec <&3 >&3
fi

NAME="$(uuidgen).ovpn"

tee -- <<- EOF
HTTP/1.0 200 OK
Content-Type: text/plain; charset=utf-8
Content-Disposition: attachment; filename="$NAME"

EOF

ROOT=/etc/local/openvpn

SERVER_TLS_CRYPT=/var/lib/local/openvpn/tls-crypt-v2-server.key
SERVER_SSL=/var/cache/local/local-certs/ovpn

WORK="$(mktemp -d)"
trap 'rm -rf -- "$WORK"' EXIT
CLIENT_TLS_CRYPT="$WORK/tls-crypt.key"

CLIENT="$(uuidgen)"
local-cert.sh --mode client --name "$CLIENT" --cert "$WORK/client.crt" --key "$WORK/client.key" --ca-cert "$SERVER_SSL/ssl.crt" --ca-key "$SERVER_SSL/ssl.key"
openvpn --tls-crypt-v2 "$SERVER_TLS_CRYPT" --genkey tls-crypt-v2-client "$CLIENT_TLS_CRYPT"

OVPN_SERVER_NAME="$(< "${CREDENTIALS_DIRECTORY:?}/o-0.ovpn-server")"

CLIENT_CA="$(< "$SERVER_SSL/ssl.crt")"
CLIENT_CRT="$(< "$WORK/client.crt")"
CLIENT_KEY="$(< "$WORK/client.key")"
CLIENT_TLS_CRYPT="$(< "$CLIENT_TLS_CRYPT")"

export -- OVPN_SERVER_NAME CLIENT_CA CLIENT_CRT CLIENT_KEY CLIENT_TLS_CRYPT

cat -- "$ROOT/common.ovpn"
envsubst < "$ROOT/client.ovpn"
