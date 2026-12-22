#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

MACHINE="$1"
ROOT="$2"
shift -- 2

: "${LOGS_DIRECTORY:?}"

: "${KERNEL:?}"
: "${INITRD:?}"
: "${MEMORY:?}"

if [[ -z ${CPUS:-} ]]; then
  NPROCS="$(nproc)"
  CPUS="$((NPROCS > 1 ? NPROCS / 2 : 1))"
fi

EXTRA=(
  # -object "memory-backend-memfd,id=storemem,size=$MEMORY,share=on"
  # -machine memory-backend=storemem
  # -chardev "socket,id=store,path=$VIRTIOFS_SOCK"
  # -device 'vhost-user-fs-pci,chardev=store,tag=virtfs0'
)
export -- SYSTEMD_VMSPAWN_QEMU_EXTRA="${EXTRA[*]} ${SYSTEMD_VMSPAWN_QEMU_EXTRA:-}"

ARGV=(
  systemd-vmspawn
  --keep-unit
  --register true

  --cpus "$CPUS"
  --ram "$MEMORY"
  --network-tap

  --vsock yes
  --forward-journal "$LOGS_DIRECTORY/$MACHINE.journal"

  --load-credential ssh.authorized_keys.root:authorized_keys

  --machine "$MACHINE"
  --image "$ROOT"
  "$@"
  --
  "systemd.hostname=$MACHINE"
  root=fstab
  init=/nix/var/nix/profiles/system/init
)
exec -- "${ARGV[@]}"
