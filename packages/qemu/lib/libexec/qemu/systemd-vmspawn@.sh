#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

MACHINE="$1"
ROOT="$2"
shift -- 2

: "${RUNTIME_DIRECTORY:?}"
: "${LOGS_DIRECTORY:?}"
RUNTIME_DIRECTORY="${RUNTIME_DIRECTORY%%:*}"

: "${MEMORY:?}"
if [[ -z ${CPUS:-} ]]; then
  NPROCS="$(nproc)"
  CPUS="$((NPROCS > 1 ? NPROCS / 2 : 1))"
fi

EXTRA=(
  -qmp "unix:$RUNTIME_DIRECTORY/qmp.sock,server=on,wait=off"
  -monitor "unix:$RUNTIME_DIRECTORY/mon.sock,server=on,wait=off"
)

{

  ID='agent'
  QGA="$RUNTIME_DIRECTORY/agent.sock"
  EXTRA+=(
    -device virtio-serial-pci
    -chardev "socket,server=on,wait=off,id=$ID,path=$QGA"
    -device "virtserialport,chardev=$ID,name=org.qemu.guest_agent.0"
  )
}

QEMU_EXTRAS=(
  -compat 'deprecated-input=crash'
  -cpu 'host,migratable=off'
)

ARGV=(
  systemd-vmspawn
  --keep-unit
  --register true

  --kvm yes
  # TODO: broker-log, https://www.freedesktop.org/software/systemd/man/latest/ptyctl.html#
  --console headless

  --cpus "$CPUS"
  --ram "$MEMORY"
  --network-tap

  --vsock yes
  --forward-journal "$LOGS_DIRECTORY/$MACHINE.journal"
  --load-credential ssh.authorized_keys.root:authorized_keys

  --machine "$MACHINE"
  --image "$ROOT"
  "$@"
)

export -- SYSTEMD_VMSPAWN_QEMU_EXTRA="${QEMU_EXTRAS[*]} ${EXTRA[*]} ${SYSTEMD_VMSPAWN_QEMU_EXTRA:-}"
exec -- "${ARGV[@]}"
