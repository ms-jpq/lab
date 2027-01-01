#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."

umask 077
WORK="$(./var/nix/bin/mktemp -d)"
trap './var/nix/bin/rm -rf -- "$WORK"' EXIT

ALGO='mldsa44-ed25519'
./var/nix/bin/ssh-keygen -q -t "$ALGO" -N '' -f "$WORK/id"
sudo cat -- "$HOME/.local/secrets/ssh-intermediate.key.asc" | ./var/nix/bin/sq --batch --quiet decrypt > "$WORK/ca.key"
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
