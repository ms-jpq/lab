#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

: "${RUN?}"
: "${PROTOCOL?}"

ROOT='/etc/local/openvpn-server'

{
  envsubst < "$ROOT/server.ovpn"
  cat -- "$ROOT/common.ovpn" "$ROOT/$PROTOCOL.server.ovpn"
} > "$RUN/server.ovpn"
