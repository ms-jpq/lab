#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

ROOT="$(realpath -- "${0%/*}/..")"
DIR="$ROOT/var/gpg"
LINK="$DIR/S.gpg-agent"
SOCKET="${GPG_EXTRA_SOCKET:-$(gpgconf --list-dirs agent-extra-socket)}"

if [[ -z ${RECUR:-} ]]; then
  mkdir -p -- "$DIR"
  trap 'RECUR=cleanup flock --nonblock --conflict-exit-code 0 "$DIR" "$0"' EXIT
  RECUR=build flock --shared "$DIR" "$0" "$@"
  exit
fi

ACL='group:nixbld allow read,write'
ARGV=(
  nix build
  --impure
  --max-jobs auto
  --out-link "$ROOT/var/result"
  --reference-lock-file "$ROOT/flake.lock"
  --include "encrypted=$ROOT/.encrypted"
  --include "gpg-home=$DIR"
)

case "$OSTYPE:$RECUR" in
linux*:build)
  ARGV+=(--option extra-sandbox-paths "$LINK=$SOCKET")
  setfacl -m g:nixbld:rw- -- "$SOCKET"
  ;;
linux*:cleanup)
  exec -- setfacl -x g:nixbld -- "$SOCKET"
  ;;
darwin*:build)
  ln -Tnf -- "$SOCKET" "$LINK"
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

while (($#)) && [[ $1 != --* ]]; do
  ARGV+=(--include "hardware/$1=$ROOT/var/machines/$1/hardware-configuration.copy.nix")
  shift -- 1
done

exec -- "${ARGV[@]}" "$@" -- "$ROOT#selectedMachines"
