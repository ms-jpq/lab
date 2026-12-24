#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."

MACHINE="$1"
CACHE=".encrypted/$MACHINE.env.asc"

FACTS="$(
  printf -- 'ENV_MACHINE=%s\n' "${MACHINE@Q}"

  ./libexec/read-facts.sh "./.facts/$MACHINE"
  ./libexec/inventory.sh --action env --inventory ./inventory.json --machine "$MACHINE" -- ./var/nix/share/sh/libexec/env.sh
)"
./libexec/compare-hash-swap.sh .encrypted "$CACHE" gpg --batch --default-recipient-self --armor --encrypt <<< "$FACTS"

RECIPIENT="$(gpg --batch --quiet --list-only --status-fd 1 --decrypt -- "$CACHE" | awk '$2 == "ENC_TO" { print $3 }')"
gpg --batch --export -- "${RECIPIENT:?}" | sponge -- ".encrypted/$MACHINE.public.gpg"
exec -- gpg --batch --quiet --decrypt -- "$CACHE"
