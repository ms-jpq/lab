#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."

OPTS='a:,m:'
LONG_OPTS='action:,machine:'
GO="$(getopt --options="$OPTS" --longoptions="$LONG_OPTS" --name="$0" -- "$@")"
eval -- set -- "$GO"

while (($#)); do
  case "$1" in
  --)
    shift -- 1
    break
    ;;
  -a | --action)
    ACTION="$2"
    shift -- 2
    ;;
  -m | --machine)
    MACHINE="$2"
    shift -- 2
    ;;
  *)
    exit 1
    ;;
  esac
done

BSH=(bash --norc --noprofile -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar)
CONN=(
  ssh
  -o 'ForwardAgent=no'
  -o 'ClearAllForwardings=yes'
  -o 'ControlMaster=auto'
  -o "ControlPath=$PWD/var/tmp/%C"
  -o 'ControlPersist=60'
)
RSY=(
  ./var/nix/bin/rsync
  --links
  --keep-dirlinks
  --recursive
  --mkpath
  --executability
  --checksum
  --filter='protect /flake.lock'
  --delete
)

if [[ -z ${LOCAL:-} ]]; then
  mkdir -p -- ./var/tmp
  CONN+=(-l root)
  SSH=("${CONN[@]}" -- "$MACHINE")
  RSY+=(--rsh "${CONN[*]@Q}" --)
fi

shell() {
  if [[ -n ${LOCAL:-} ]]; then
    "$@"
  else
    # shellcheck disable=SC2029
    "${SSH[@]}" "${*@Q}"
  fi
}

case "$ACTION" in
env)
  SCRIPT="$1"
  shell "${BSH[@]}" < "$SCRIPT"
  ;;
sync)
  SRC="$1"
  DST="/etc/local/nix/"
  if [[ -n ${LOCAL:-} ]]; then
    if ((EUID)); then
      RSY=(sudo -- "${RSY[@]}")
    fi
    "${RSY[@]}" "$SRC" "$DST"
  else
    "${RSY[@]}" "$SRC" "$MACHINE:$DST"
  fi
  ;;
exec)
  shell "${BSH[@]}" "$@"
  ;;
deploy)
  SRC="$1"
  shift -- 1
  if [[ -n ${LOCAL:-} ]]; then
    CMD=(
      nix build
      --extra-experimental-features 'nix-command flakes'
      --no-link
      "path:/etc/local/nix#deploy.nodes.$MACHINE.profiles.system.path"
      "$@"
    )
  else
    LOCK="$PWD/var/machines/$MACHINE/flake.lock"
    PIN="$(
      "${SSH[@]}" "${BSH[@]}" << BASH
cd -- /etc/local/nix
nix --extra-experimental-features 'nix-command flakes' flake lock path:.
nix --extra-experimental-features 'nix-command flakes' eval --raw --no-update-lock-file 'path:.#deploy.nodes.'${MACHINE@Q}'.profiles.system.path.drvPath' >&2
cat -- flake.lock
BASH
    )"
    printf -- '%s\n' "$PIN" > "$LOCK"

    CMD=(
      ./var/nix/bin/deploy
      --hostname "$MACHINE"
      --ssh-user root
      --ssh-opts "-o ControlPath=none ${CONN[*]:1}"
      "path:$SRC#$MACHINE.system"
      "$@" --
      --reference-lock-file "$LOCK"
      --no-update-lock-file
      --no-write-lock-file
    )
  fi
  exec -- "${CMD[@]}"
  ;;
*)
  set -x
  exit 2
  ;;
esac
