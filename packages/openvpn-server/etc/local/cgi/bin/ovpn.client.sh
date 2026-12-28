#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

IFS=@ read -r SERVER REMOTE < "${CREDENTIALS_DIRECTORY:?}/openvpn-server.name"
: "${SERVER:?}" "${REMOTE:?}"

if ! [[ -t 1 ]]; then
  exec <&3 >&3
fi

NAME="$(uuid -v 4).ovpn"

tee -- <<- EOF
HTTP/1.0 200 OK
Content-Type: text/plain; charset=utf-8
Content-Disposition: attachment; filename="$NAME"

EOF

SERVER_TLS_CRYPT="$CREDENTIALS_DIRECTORY/tls-crypt-v2-server.key"

WORK="$(mktemp -d)"
trap 'rm -rf -- "$WORK"' EXIT
CLIENT_TLS_CRYPT="$WORK/tls-crypt.key"

CLIENT="$(uuid -v 4)"
local-cert.sh --mode client --name "$CLIENT" --in-ca-pem "$CREDENTIALS_DIRECTORY/ssl.pem" --out-cert "$WORK/client.crt" --out-key "$WORK/client.key"
openvpn --tls-crypt-v2 "$SERVER_TLS_CRYPT" --genkey tls-crypt-v2-client "$CLIENT_TLS_CRYPT"

SERVER_CA="$(< /etc/local/mtls/ca.crt)"
CLIENT_CRT="$(< "$WORK/client.crt")"
CLIENT_KEY="$(< "$WORK/client.key")"
CLIENT_TLS_CRYPT="$(< "$CLIENT_TLS_CRYPT")"

export -- REMOTE SERVER SERVER_CA CLIENT_CRT CLIENT_KEY CLIENT_TLS_CRYPT

cd -- /etc/local/openvpn
cat -- common.ovpn common-client.ovpn guest-client.ovpn | IFACE=tun envsubst
