#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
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

SH="./var/sh"
INVENTORY='./inventory.json'

if [[ ${MACHINES[*]} != '*' ]]; then
  for MACHINE in "${MACHINES[@]}"; do
    if ! [[ -d "machines/$MACHINE" ]]; then
      set -x
      exit 1
    fi
  done
fi

if [[ -z ${UNDER:-} ]]; then
  if ! ((EX)); then
    MAKE_ARGS=()
    if ((DIFF)); then
      MAKE_ARGS+=(DIFF=1)
    fi
    make local "${MAKE_ARGS[@]}" MACHINE="${MACHINES[*]}" >&2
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
  if ((DIFF)); then
    exec -- git diff --no-index --no-prefix -- "./var/tmp/machines/$MACHINE/fs" "./var/diff/machines/$MACHINE/fs"
  fi

  EXEC=(
    ./libexec/inventory.sh
    --inventory "$INVENTORY"
    --machine "$MACHINE"
    --action
  )
  if ((EX)); then
    ESC="${*@Q}"
  else
    SRC="./var/tmp/machines/$MACHINE/fs"
    "${EXEC[@]}" exec <<< "$(< "$SH/libexec/essentials.sh")"
    "${EXEC[@]}" sync -- "$SRC/"
    printf -v ESC -- '%q ' nix build --extra-experimental-features 'nix-command flakes' --impure --no-link --no-write-lock-file "path:/etc/local/nix#deploy.nodes.$MACHINE.profiles.system.path" "$@"
  fi
  "${EXEC[@]}" exec -- -c "$ESC"
fi
