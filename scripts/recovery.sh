#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."

umask 077
WORK="$(./var/nix/bin/mktemp -d)"
trap './var/nix/bin/rm -rf -- "$WORK"' EXIT

./var/nix/bin/ssh-keygen -q -t ed25519 -N '' -f "$WORK/id"
./var/nix/bin/sq --batch --quiet decrypt -- .encrypted/mtls.ca.pem.asc | ./var/nix/bin/openssl pkey -out "$WORK/ca.key"
./var/nix/bin/ssh-keygen -s "$WORK/ca.key" -I "recovery" -n root -V -1m:+5m -O clear -O permit-pty "$WORK/id.pub"
./var/nix/bin/rm -- "$WORK/ca.key"

SSH=(
  ./var/nix/bin/ssh
  -S none
  -o ControlMaster=no
  -o ControlPersist=no
  -o BatchMode=yes
  -o PreferredAuthentications=publickey
  -o IdentitiesOnly=yes
  -o IdentityAgent=none
  -i "$WORK/id"
  -o "CertificateFile=$WORK/id-cert.pub"
  -l root
)
"${SSH[@]}" "$@"
