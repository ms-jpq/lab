#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

ROOT="$(realpath -- "${0%/*}/..")"
DIR="$ROOT/var/gpg"
LINK="$DIR/S.gpg-agent"
SOCKET="${GPG_EXTRA_SOCKET:-$(gpgconf --list-dirs agent-extra-socket)}"

mkdir -p -- "$DIR"

ARGV=(
  nix build
  --impure
  --include "encrypted=$ROOT/.encrypted"
  --include "gpg-home=$DIR"
)

case "$OSTYPE" in
linux*)
  ARGV+=(--option extra-sandbox-paths "$LINK=$SOCKET")

  setfacl -m g:nixbld:rw- -- "$SOCKET"
  trap 'setfacl -x g:nixbld -- "$SOCKET"' EXIT
  ;;
darwin*)
  ACL='group:nixbld allow read,write'

  ln -- "$SOCKET" "$LINK"
  trap 'unlink -- "$LINK"' EXIT
  /bin/chmod +a "$ACL" "$LINK"
  trap '/bin/chmod -a "$ACL" "$LINK"; unlink -- "$LINK"' EXIT
  ;;
*)
  set -x
  exit 2
  ;;
esac

"${ARGV[@]}" "$@"
