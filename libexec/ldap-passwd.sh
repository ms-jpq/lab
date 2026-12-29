#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."
umask 077

MACHINE="$1"
if ! [[ -f .facts/machines/$MACHINE/.json ]]; then
  set -x
  exit 2
fi

ACCOUNT="u$(./var/nix/bin/openssl rand -hex 64)"
PASSWORD="$(./var/nix/bin/openssl rand -hex 64)"

HASH="$(printf -- '%s' "$PASSWORD" | ./var/nix/bin/slappasswd -n -T /dev/stdin)"
printf -- '%s:%s\n' "$ACCOUNT" "$HASH" >> ".facts/machines/$1/.passwd"

printf -- '%s\n' "$ACCOUNT" >&2
printf -- '%s\n' "$PASSWORD"
