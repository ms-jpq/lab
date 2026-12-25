#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}"

OPTS='sm:edk'
LONG_OPTS='secrets,machine:,exec,diff,k8s'
GO="$(getopt --options="$OPTS" --longoptions="$LONG_OPTS" --name="$0" -- "$@")"
eval -- set -- "$GO"

SECRETS=0
MACHINES=()
EX=0
DIFF=0
K8S=0
while (($#)); do
  case "$1" in
  --)
    shift -- 1
    break
    ;;
  -s | --secrets)
    SECRETS=1
    shift -- 1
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
  -k | --k8s)
    K8S=1
    shift -- 1
    ;;
  *)
    exit 1
    ;;
  esac
done

if ((K8S)); then
  if ((SECRETS || EX || DIFF || $# || ! ${#MACHINES[@]})); then
    set -x
    exit 2
  fi
  mkdir -p -- ./var/tmp
  printf -- '%s\0' "${MACHINES[@]}" | xargs -r -0 -I % -P 0 -- ./k8s/libexec/sync.sh % ./var/tmp/%-build ./var/tmp/%-dist
  exit
fi

if [[ ${MACHINES[*]} != '*' ]]; then
  for MACHINE in "${MACHINES[@]}"; do
    if ! [[ -f "machines/$MACHINE/default.nix" ]]; then
      set -x
      exit 1
    fi
  done
fi

if ((SECRETS)); then
  shopt -u failglob
  if (($#)); then
    set -x
    exit 2
  fi

  export -- PATH="$PWD/var/nix/bin:$PATH"
  ./var/nix/bin/mtls-ca
  ./var/nix/bin/ovpn-tls-crypt
  find ./clusters -mindepth 1 -maxdepth 1 -type d -printf '%f\0' | xargs -r -0 -n 1 -P 0 -- ./var/nix/bin/flux-sops
  for SRC in .facts/*.htpasswd; do
    ./libexec/compare-hash-swap.sh ./.encrypted "./.encrypted/${SRC##*/}.asc" gpg --batch --default-recipient-self --armor --encrypt < "$SRC"
  done
  if ((${#MACHINES[@]})); then
    printf -- '%s\0' "${MACHINES[@]}" | xargs -r -0 -n 1 -P 0 -- ./libexec/discover.sh
  fi
  exit 0
fi

SH="./var/nix/share/sh"
INVENTORY='./inventory.json'
BUILDS='./var/result'
DIFFS='./var/diff-result'

if [[ -z ${UNDER:-} ]]; then
  if ! ((EX)); then
    LINK="$BUILDS"
    if ((DIFF)); then
      LINK="$DIFFS"
    fi
    ./libexec/build-machine.sh "${MACHINES[@]}" --out-link "$LINK"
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
    exec -- git diff --no-index --no-prefix -- "$BUILDS/$MACHINE/" "$DIFFS/$MACHINE/"
  fi

  EXEC=(
    ./libexec/inventory.sh
    --inventory "$INVENTORY"
    --machine "$MACHINE"
    --action
  )
  if ((EX)); then
    ESC="${*@Q}"
    exec -- "${EXEC[@]}" exec -- -c "$ESC"
  else
    SRC="$(realpath -e -- "$BUILDS/$MACHINE")"
    "${EXEC[@]}" exec <<< "$(< "$SH/libexec/essentials.sh")"
    "${EXEC[@]}" sync -- "$SRC/"
    exec -- "${EXEC[@]}" deploy -- "$SRC" "$@"
  fi
fi
