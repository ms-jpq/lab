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
DAYS=6969

SERVER_TLS_CRYPT=/var/lib/local/openvpn/tls-crypt-v2-server.key
SERVER_SSL=/var/cache/local/local-certs/ovpn
SERVER_CRT="$SERVER_SSL/ssl.crt"
SERVER_KEY="$SERVER_SSL/ssl.key"

SUBJ="/CN=$(uuidgen)"
WORK="$(mktemp -d)"
trap 'rm -rf -- "$WORK"' EXIT
CLIENT_KEY="$WORK/client.key"
CLIENT_REQ="$WORK/client.csr"
CLIENT_CRT_SIGNED="$WORK/signed.crt"
CLIENT_TLS_CRYPT="$WORK/tls-crypt.key"

openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -subj "$SUBJ" -keyout "$CLIENT_KEY" -out "$CLIENT_REQ"
openssl x509 -req -days "$DAYS" -CA "$SERVER_CRT" -CAkey "$SERVER_KEY" -in "$CLIENT_REQ" -out "$CLIENT_CRT_SIGNED"
openvpn --tls-crypt-v2 "$SERVER_TLS_CRYPT" --genkey tls-crypt-v2-client "$CLIENT_TLS_CRYPT"

# shellcheck disable=SC1091
source -- /etc/local/default/o-0.ovpn.env

CLIENT_CA="$(< "$SERVER_CRT")"
CLIENT_CRT="$(< "$CLIENT_CRT_SIGNED")"
CLIENT_KEY="$(< "$CLIENT_KEY")"
CLIENT_TLS_CRYPT="$(< "$CLIENT_TLS_CRYPT")"

export -- OVPN_SERVER_NAME CLIENT_CA CLIENT_CRT CLIENT_KEY CLIENT_TLS_CRYPT

cat -- "$ROOT/common.ovpn"
envsubst < "$ROOT/client.ovpn"
