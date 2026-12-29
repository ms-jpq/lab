#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."

MACHINE="$1"
DIR=".encrypted/machines/$MACHINE"
ENV_FILE="$DIR/.env.asc"

FACTS="$(
  printf -- '%s\n' "ENV_MACHINE=$MACHINE"
  ./libexec/read-facts.sh "./.facts/machines/$MACHINE/"
  ./libexec/inventory.sh --action env --inventory ./inventory.json --machine "$MACHINE" -- ./var/nix/share/sh/libexec/env.sh
)"
./libexec/encrypt.sh "$ENV_FILE" <<< "$FACTS"

RECIPIENT="$(gpg --batch --quiet --list-only --status-fd 1 --decrypt -- "$ENV_FILE" | awk '$2 == "ENC_TO" { print $3 }')"
gpg --batch --export -- "${RECIPIENT:?}" | sponge -- "$DIR/public.gpg"
exec -- gpg --batch --quiet --decrypt -- "$ENV_FILE"
