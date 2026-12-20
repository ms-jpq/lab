#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

ARGV=(
  nix build
  --impure
  --override-input encrypted path:./.encrypted
)

case "$OSTYPE" in
linux*)
  SOCKET="${GPG_EXTRA_SOCKET:-$(gpgconf --list-dirs agent-extra-socket)}"
  ARGV+=(--option extra-sandbox-paths "/homeless-shelter/.gnupg/S.gpg-agent=$SOCKET")

  setfacl -m g:nixbld:rw- -- "$SOCKET"
  ;;
darwin*)
  ;;
*)
  set -x
  exit 2
  ;;
esac

exec -- "${ARGV[@]}" "$@"
