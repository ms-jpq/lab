#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

MACHINE="$1"
shift -- 1

ROOT="$(realpath -- "${0%/*}/..")"
DIR="$ROOT/var/gpg"
LINK="$DIR/S.gpg-agent"
SOCKET="${GPG_EXTRA_SOCKET:-$(gpgconf --list-dirs agent-extra-socket)}"

if [[ -z ${GPG_LOCK:-} ]]; then
  mkdir -p -- "$DIR"
  trap 'GPG_LOCK=cleanup flock --nonblock --conflict-exit-code 0 "$DIR" "$0" "$MACHINE"' EXIT
  GPG_LOCK=build flock --shared "$DIR" "$0" "$MACHINE" "$@"
  exit
fi

ACL='group:nixbld allow read,write'
ARGV=(
  nix build
  --impure
  --reference-lock-file "$ROOT/flake.lock"
  --include "encrypted=$ROOT/.encrypted"
  --include "gpg-home=$DIR"
  --include "hardware=$ROOT/var/machines/$MACHINE/hardware-configuration.copy.nix"
)

case "$OSTYPE:$GPG_LOCK" in
linux*:build)
  ARGV+=(--option extra-sandbox-paths "$LINK=$SOCKET")
  setfacl -m g:nixbld:rw- -- "$SOCKET"
  ;;
linux*:cleanup)
  exec -- setfacl -x g:nixbld -- "$SOCKET"
  ;;
darwin*:build)
  ln -f -- "$SOCKET" "$LINK"
  /bin/chmod +a "$ACL" "$LINK"
  ;;
darwin*:cleanup)
  if [[ -S $LINK ]]; then
    unlink -- "$LINK"
    /bin/chmod -a "$ACL" "$SOCKET"
  fi
  exit
  ;;
*)
  set -x
  exit 2
  ;;
esac

exec -- "${ARGV[@]}" "$@" -- "$ROOT#machines.$MACHINE"
