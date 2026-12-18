#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -o pipefail
shopt -s inherit_errexit

cd -- "${0%/*}"

OPTS='m:,e,d'
LONG_OPTS='machine:,exec,diff'
GO="$(getopt --options="$OPTS" --longoptions="$LONG_OPTS" --name="$0" -- "$@")"
eval -- set -- "$GO"

MACHINES=()
DIFF=0
EX=0
while (($#)); do
  case "$1" in
  --)
    shift -- 1
    break
    ;;
  -m | --machine)
    MACHINES+=("$2")
    shift -- 2
    ;;
  -e | --exec)
    EX=1
    shift -- 1
    ;;
  -d | --diff)
    DIFF=1
    shift -- 1
    ;;
  *)
    exit 1
    ;;
  esac
done

export PATH="$PWD/var/nix/bin:$PATH"
INVENTORY='./inventory.json'

: "${MACHINES[0]:?specify -m MACHINE}"
for MACHINE in "${MACHINES[@]}"; do
  if ! [[ -f machines/$MACHINE/build.nix ]]; then
    set -x
    exit 2
  fi
done

if [[ -z ${UNDER:-} ]]; then
  if ! ((EX)); then
    MAKE_ARGS=()
    if ((DIFF)); then
      MAKE_ARGS+=(DIFF=1)
    fi
    LOCAL=1 make MACHINE="${MACHINES[*]}" facts "${MAKE_ARGS[@]}" >&2
  fi

  TEE=(tee)
  PAR=0
  if ((DIFF)); then
    ARGV=(--diff)
    PAR=1
    TEE=(diffnav)
  elif ((EX)); then
    ARGV=(--exec)
  else
    ARGV=()
  fi
  printf -- '%s\0' "${MACHINES[@]}" | UNDER=1 xargs -r -0 -I % -P "$PAR" -- "$0" --machine % "${ARGV[@]}" -- "$@" | "${TEE[@]}"
  exit
else
  MACHINE="${MACHINES[*]}"
  if ((EX)); then
    exec -- ./libexec/inventory.sh --inventory "$INVENTORY" --machine "$MACHINE" --action exec -- -c "${*@Q}"
  fi
  DIR="./var/tmp/machines/$MACHINE"
  if ((DIFF)); then
    DIR="./var/diff/machines/$MACHINE"
  fi
  TREE="$(nix-build "machines/$MACHINE/build.nix" --arg pkgs '(import (import ./libexec/shellrc.nix) {}).channels.stable' --arg facts "$DIR/mach.env" --no-out-link)"
  umask 077
  rsync --recursive --links --perms --chmod=u+w --delete -- "$TREE/" "$DIR/fs/"
  LINK_ROOT="machines/$MACHINE" ./libexec/render.sh m8 "$DIR/fs" "$DIR/mach.sec"
  if ((DIFF)); then
    exec -- git diff --no-index --no-prefix -- "./var/tmp/machines/$MACHINE/fs" "$DIR/fs"
  fi
  printf -- '%s\n' "$DIR/fs"
fi
