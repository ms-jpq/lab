#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

IFS=@ read -r SERVER REMOTE <<< "$(< "$1")"
: "${SERVER:?}"
: "${REMOTE:?}"

export -- SERVER REMOTE

cd -- /etc/local/openvpn
exec -- envsubst2.sh "${PROFILE:?}" common.ovpn common-client.ovpn mtls-client.ovpn
