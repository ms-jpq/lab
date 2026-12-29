#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

cd -- "${0%/*}/.."

OPTS='a:,i:,m:'
LONG_OPTS='action:,inventory:,machine:'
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
  -i | --inventory)
    INVENTORY="$2"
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

JQE=(jq --exit-status)
JQER=("${JQE[@]}" --raw-output)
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
  # TODO: --executability https://github.com/RsyncProject/rsync/pull/1148
  --perms
  --checksum
  --filter='protect /flake.lock'
  --delete
)

conn() {
  mkdir -p -- var/tmp

  # shellcheck disable=SC2016
  JSON="$("${JQER[@]}" --arg key "$MACHINE" '.[$key] // {}' "$INVENTORY")"
  # shellcheck disable=SC2016
  HOST="$("${JQER[@]}" --arg host "$MACHINE" '.host // $host' <<< "$JSON")"
  USER="$("${JQER[@]}" '.user // "root"' <<< "$JSON")"
  OPTS="$(jq --raw-output '(.options // [])[]' <<< "$JSON")"
  readarray -t -- OPTIONS <<< "$OPTS"
  OOS=()
  for O in "${OPTIONS[@]}"; do
    if [[ -n $O ]]; then
      OOS+=("$O")
    fi
  done

  CONN+=("${OOS[@]}" -l "$USER")
  SSH=("${CONN[@]}" -- "$HOST")
  RSY+=(--rsh "${CONN[*]@Q}" --)
}

shell() {
  if [[ -n ${LOCAL:-} ]]; then
    "$@"
  else
    conn
    # shellcheck disable=SC2029
    "${SSH[@]}" "${*@Q}"
  fi
}

case "$ACTION" in
gen)
  if [[ -f $INVENTORY ]]; then
    ACC="$(< "$INVENTORY")"
  else
    ACC='{}'
  fi

  read -r -d '' -- JSON << JSON || true
{
  "host": null,
  "user": "root",
  "options": []
}
JSON

  # shellcheck disable=SC2016
  for m in machines/*/; do
    m="${m#*/}"
    m="${m%/}"
    LEAF="$("${JQE[@]}" --arg val "$m" '.host = $val' <<< "$JSON")"
    ACC="$("${JQE[@]}" --arg key "$m" --argjson val "$LEAF" '.[$key] = .[$key] // $val' <<< "$ACC")"
  done
  printf -- '%s\n' "$ACC" > "$INVENTORY"
  "${JQE[@]}" <<< "$ACC"
  ;;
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
    conn
    "${RSY[@]}" "$SRC" "$HOST:$DST"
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
    conn
    LOCK="$PWD/var/machines/$MACHINE/flake.lock"
    PIN="$(
      "${SSH[@]}" "${BSH[@]}" << 'BASH'
cd -- /etc/local/nix
nix --extra-experimental-features 'nix-command flakes' flake lock path:.
cat flake.lock
BASH
    )"
    printf -- '%s\n' "$PIN" > "$LOCK"

    CMD=(
      ./var/nix/bin/deploy
      --hostname "$HOST"
      --ssh-user "$USER"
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
