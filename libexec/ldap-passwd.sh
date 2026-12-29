#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."
umask 077

USERNAME="$1"
shift -- 1

PASSWORD="$(./var/nix/bin/openssl rand -hex 64)"
for MACHINE in "$@"; do
  HASH="$(printf -- '%s' "$PASSWORD" | ./var/nix/bin/slappasswd -n -T /dev/stdin)"

  FILE=".facts/machines/$MACHINE/.passwd"
  {
    if [[ -f $FILE ]]; then
      awk -F: -v USERNAME="$USERNAME" 'tolower($1) != tolower(USERNAME)' "$FILE"
    fi
    printf -- '%s\n' "$USERNAME:$HASH"
  } | ./var/nix/bin/sponge -- "$FILE"
done

printf -- '%s' "$PASSWORD"
