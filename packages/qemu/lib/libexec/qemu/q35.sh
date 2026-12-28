#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

LONG_OPTS='name:,cpu:,cpu-flags:,mem:,qmp:,monitor:,qga:,boot:,tpm:,vnc-dir:,tap:,iscsi:,drive:,macvtap:,vfio:,mdev:,usb:,disc:'
GO="$(getopt --options='' --longoptions="$LONG_OPTS" --name="$0" -- "$@")"
eval -- set -- "$GO"

NAME="$(uuid -v 4)"
CPU_FLAGS=()
TAPS=()
DRIVES=()
VFIO=()
MDEVS=()
USBS=()
CDS=()
while (($#)); do
  case "$1" in
  --name)
    NAME="$2"
    shift -- 2
    ;;
  --cpu)
    CPUS="$2"
    shift -- 2
    ;;
  --cpu-flags)
    if [[ -n $2 ]]; then
      CPU_FLAGS+=("$2")
    fi
    shift -- 2
    ;;
  --mem)
    MEM="$2"
    shift -- 2
    ;;
  --qmp)
    QMP="$2"
    shift -- 2
    ;;
  --monitor)
    MONITOR="$2"
    shift -- 2
    ;;
  --qga)
    QGA="$2"
    shift -- 2
    ;;
  --boot)
    case "${2,,}" in
    uefi)
      BIOS='/run/current-system/sw/FV/OVMF.fd'
      ;;
    bios)
      BIOS=''
      ;;
    '' | /*)
      BIOS="$2"
      ;;
    *)
      set -x
      exit 1
      ;;
    esac
    shift -- 2
    ;;
  --tpm)
    TPM="$2"
    shift -- 2
    ;;
  --vnc-dir)
    VNC_DIR="$2"
    shift -- 2
    ;;
  --tap)
    TAP="$2"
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
  --macvtap)
    TAPS+=("$2")
    shift -- 2
    ;;
  --vfio)
    VFIO+=("$2")
    shift -- 2
    ;;
  --mdev)
    MDEVS+=("$2")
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

if [[ -z ${CPUS:-} ]]; then
  NPROCS="$(nproc)"
  CPUS="cpus=$((NPROCS / 2))"
fi

FEATS=(
  host
  host-phys-bits=on
  hv-passthrough=on
  migratable=off
  "${CPU_FLAGS[@]}"
)

IFS=','
CPUF="${FEATS[*]}"
unset -- IFS

ARGV=(
  qemu-system-x86_64
  -name "$NAME,debug-threads=on"
)

if ((EUID == 0)); then
  ARGV+=(-run-with user=qemu)
fi

if [[ -n ${CREDENTIALS_DIRECTORY:-} ]]; then
  SMBIOS="$(mktemp)"
  {
    printf -- '%s' 'io.systemd.credential.binary:ssh.authorized_keys.root='
    base64 --wrap=0 -- "$CREDENTIALS_DIRECTORY/authorized_keys"
  } > "$SMBIOS"
  ARGV+=(-smbios "type=11,path=$SMBIOS")
fi

if [[ -n ${PIDFILE:-} ]]; then
  ARGV+=(
    -pidfile "$PIDFILE"
    -daemonize
  )
fi

ARGV+=(
  -compat 'deprecated-input=crash'
  -nodefaults
  -no-user-config
  -machine 'type=q35,smm=on,accel=kvm,kernel-irqchip=split,vmport=off'
  -cpu "$CPUF"
  -smp "$CPUS"
  -m "${MEM:-size=8G}"
)

if [[ -n ${BIOS:-} ]]; then
  ARGV+=(-bios "$BIOS")
fi

ARGV+=(
  -device 'virtio-rng-pci-non-transitional'
  # Windows Sucks
  # -device 'virtio-balloon-pci-non-transitional,deflate-on-oom=on,free-page-reporting=on'
)

if [[ -n ${QMP:-} ]]; then
  ARGV+=(-qmp "unix:$QMP,server,nowait")
fi

if [[ -n ${MONITOR:-} ]]; then
  ARGV+=(-monitor "unix:$MONITOR,server,nowait")
fi

if [[ -n ${QGA:-} ]]; then
  ID='agent'
  ARGV+=(
    -device 'virtio-serial-pci'
    -chardev "socket,server=on,wait=off,id=$ID,path=$QGA"
    -device "virtserialport,chardev=$ID,name=org.qemu.guest_agent.0"
  )
fi

if [[ -n ${TPM:-} ]]; then
  ID1='chtp0'
  ID2='tpm0'
  ARGV+=(
    -chardev "socket,id=$ID1,path=$TPM"
    -tpmdev "emulator,id=$ID2,chardev=$ID1"
    -device "tpm-tis,tpmdev=$ID2"
  )
fi

ARGV+=(
  -device 'virtio-keyboard-pci'
  -device 'virtio-tablet-pci'
)

if [[ -n ${VNC_DIR:-} ]]; then
  AUD='aud0'
  ARGV+=(
    -display "vnc=unix:$VNC_DIR/vnc.sock,websocket=unix:$VNC_DIR/websocket.sock"
    -device 'virtio-vga'
    -device "virtio-sound-pci,audiodev=$AUD"
    -audiodev "driver=none,id=$AUD"
  )
else
  ARGV+=(-nographic)
fi

NIC='virtio-net-pci-non-transitional'
if [[ -n ${TAP:-} ]]; then
  ID="br0"
  ARGV+=(
    -netdev "tap,vhost=on,id=$ID,ifname=$TAP,script=no,downscript=no"
    -device "$NIC,netdev=$ID"
  )
fi

for IDX in "${!TAPS[@]}"; do
  ID="tap$IDX"
  MACVTAP="${TAPS[$IDX]}"
  SYS="/sys/class/net/$MACVTAP"
  IFI="$(< "$SYS/ifindex")"
  MACADDR="$(< "$SYS/address")"
  exec {FD}<> "/dev/tap$IFI"
  ARGV+=(
    -netdev "tap,vhost=on,id=$ID,fd=$FD"
    -device "$NIC,netdev=$ID,mac=$MACADDR"
  )
done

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
  if [[ -b $DRIVE ]]; then
    DRIVER='host_device'
  else
    DRIVER='file'
  fi
  ARGV+=(
    -object "iothread,id=$IOTHREAD"
    -blockdev "${BLKOPTS}file.driver=$DRIVER,node-name=$ID,file.filename=$DRIVE"
    -device "virtio-blk-pci-non-transitional,drive=$ID,iothread=$IOTHREAD"
  )
done

for VF in "${VFIO[@]}"; do
  ARGV+=(-device "vfio-pci-nohotplug,host=$VF")
done

for MDEV in "${MDEVS[@]}"; do
  # display=on,ramfb=on,x-igd-opregion=on
  ARGV+=(-device "vfio-pci-nohotplug,sysfsdev=$MDEV")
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

ARGV+=("$@")

printf -- '%q ' "${ARGV[@]}"
printf -- '\n'
exec -- "${ARGV[@]}"
