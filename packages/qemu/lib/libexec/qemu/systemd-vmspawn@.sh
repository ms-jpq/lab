#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

LONG_OPTS='vnc-dir:,iscsi:,drive:,vfio:,usb:,disc:'
GO="$(getopt --options='' --longoptions="$LONG_OPTS" --name="$0" -- "$@")"
eval -- set -- "$GO"

: "${RUNTIME_DIRECTORY:?}"
: "${LOGS_DIRECTORY:?}"
: "${VMSPAWN_EXTRA_ARGS:?}"
RUNTIME_DIRECTORY="${RUNTIME_DIRECTORY%%:*}"

DRIVES=()
VFIO=()
USBS=()
CDS=()
while (($#)); do
  case "$1" in
  --vnc-dir)
    VNC_DIR="$2"
    shift -- 2
    ;;
  --iscsi)
    INITIATOR_NAME="$2"
    shift -- 2
    ;;
  --drive)
    DRIVES+=("$2")
    shift -- 2
    ;;
  --vfio)
    VFIO+=("$2")
    shift -- 2
    ;;
  --usb)
    USBS+=("$2")
    shift -- 2
    ;;
  --disc)
    CDS+=("$2")
    shift -- 2
    ;;
  --)
    shift -- 1
    break
    ;;
  *)
    exit 1
    ;;
  esac
done

MACHINE="$1"
FAKE_ROOT="$2"
shift -- 2
: "${DRIVES[0]:?}"

: "${MEMORY:?}"
if [[ -z ${CPUS:-} ]]; then
  NPROCS="$(nproc)"
  CPUS="$((NPROCS > 1 ? NPROCS / 2 : 1))"
fi

ARGV=(-run-with user=qemu -compat 'deprecated-input=crash')

ARGV+=(
  -monitor "unix:$RUNTIME_DIRECTORY/mon.sock,server=on,wait=off"
)

{

  ID='agent'
  QGA="$RUNTIME_DIRECTORY/agent.sock"
  ARGV+=(
    -device virtio-serial-pci
    -chardev "socket,server=on,wait=off,id=$ID,path=$QGA"
    -device "virtserialport,chardev=$ID,name=org.qemu.guest_agent.0"
  )
}

if [[ -n ${VNC_DIR:-} ]]; then
  ARGV+=(
    -device 'virtio-keyboard-pci'
    -device 'virtio-tablet-pci'
  )
  AUD='aud0'
  ARGV+=(
    -display "vnc=unix:$VNC_DIR/vnc.sock,websocket=unix:$VNC_DIR/websocket.sock"
    -device 'virtio-vga'
    -device "virtio-sound-pci,audiodev=$AUD"
    -audiodev "driver=none,id=$AUD"
  )
fi

if [[ -n ${INITIATOR_NAME:-} ]]; then
  ARGV+=(-iscsi "initiator-name=$INITIATOR_NAME")
fi

BLKDEV_OPTIONS=(
  raw
  file.aio=io_uring
  cache.direct=on
)
printf -v BLKOPTS -- '%s,' "${BLKDEV_OPTIONS[@]}"
for IDX in "${!DRIVES[@]}"; do
  DRIVE="${DRIVES[$IDX]}"
  ID="blk$IDX"
  IOTHREAD="io$IDX"
  BOOT=
  if ! ((IDX)) && [[ -n ${ROOT_BOOTINDEX:-} ]]; then
    BOOT=",bootindex=$ROOT_BOOTINDEX"
  fi
  if [[ -b $DRIVE ]]; then
    DRIVER='host_device'
  else
    DRIVER='file'
  fi
  ARGV+=(
    -object "iothread,id=$IOTHREAD"
    -blockdev "${BLKOPTS}file.driver=$DRIVER,node-name=$ID,file.filename=$DRIVE"
    -device "virtio-blk-pci-non-transitional,drive=$ID,iothread=$IOTHREAD$BOOT"
  )
done

for VF in "${VFIO[@]}"; do
  ARGV+=(-device "vfio-pci-nohotplug,host=$VF")
done

if ((${#USBS[@]})); then
  ID='xhci'
  ARGV+=(-device "qemu-xhci,id=$ID")
  for USB in "${USBS[@]}"; do
    ARGV+=(-device "usb-host,bus=$ID.0,$USB")
  done
fi

for IDX in "${!CDS[@]}"; do
  CD="${CDS[$IDX]}"
  ID="cd$IDX"
  ARGV+=(
    -blockdev "${BLKOPTS}file.driver=file,read-only=on,node-name=$ID,file.filename=$CD"
    -device "virtio-blk-pci-non-transitional,drive=$ID"
  )
done

# shellcheck disable=SC2206
VMSPAWN=(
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
  --image "$FAKE_ROOT"
  $VMSPAWN_EXTRA_ARGS
)

export -- SYSTEMD_VMSPAWN_QEMU_EXTRA="${ARGV[*]} $*"
exec -- "${VMSPAWN[@]}"
