#!/usr/bin/env -S -- bash -Eeuo pipefail -O inherit_errexit -O dotglob -O nullglob -O extglob -O failglob -O globstar

set -Eeuo pipefail
shopt -s inherit_errexit

LONG_OPTS='name:,cpu:,mem:,qmp:,monitor:,console:,qga:,tap:,kernel:,initrd:,virtiofs:,drive:,root:,macvtap:'
GO="$(getopt --options='' --longoptions="$LONG_OPTS" --name="$0" -- "$@")"
eval -- set -- "$GO"

NAME="$(uuidgen)"
VIRTIOFS_SHARES=()
DRIVES=()
TAPS=()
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
  --console)
    CONSOLE="$2"
    shift -- 2
    ;;
  --qga)
    QGA="$2"
    shift -- 2
    ;;
  --tap)
    TAP="$2"
    shift -- 2
    ;;
  --kernel)
    KERNEL="$2"
    shift -- 2
    ;;
  --initrd)
    INITRD="$2"
    shift -- 2
    ;;
  --virtiofs)
    VIRTIOFS_SHARES+=("$2")
    shift -- 2
    ;;
  --drive)
    DRIVES+=("$2")
    shift -- 2
    ;;
  --root)
    ROOT="$2"
    shift -- 2
    ;;
  --macvtap)
    TAPS+=("$2")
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

ARGV=(
  qemu-system-x86_64
  -name "$NAME,debug-threads=on"
)

if [[ -n ${CREDENTIALS_DIRECTORY:-} ]]; then
  ARGV+=(-fw_cfg "name=opt/io.systemd.credentials/ssh.authorized_keys.root,file=$CREDENTIALS_DIRECTORY/authorized_keys")
  if [[ -f $CREDENTIALS_DIRECTORY/vmm.notify_socket ]]; then
    ARGV+=(-fw_cfg "name=opt/io.systemd.credentials/vmm.notify_socket,file=$CREDENTIALS_DIRECTORY/vmm.notify_socket")
  fi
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
  -nographic
  # TODO: x-option-roms=off?
  -machine 'microvm,pit=off,pic=off,isa-serial=off,rtc=on,accel=kvm'
  -cpu 'host,migratable=off'
  -smp "$CPUS"
  -m "${MEM:=1G}"
)

KERNEL_COMMANDS=(
  reboot=triple
  panic=-1
  console=hvc0
  "systemd.hostname=$NAME"
  "root=$ROOT"
)

if [[ -n ${INIT:-} ]]; then
  KERNEL_COMMANDS+=("init=$INIT")
fi

ARGV+=(
  -kernel "$KERNEL"
  -initrd "$INITRD"
  -append "${KERNEL_COMMANDS[*]}"
)

CON='con0'
ARGV+=(
  -device 'virtio-serial-device'
  -device "virtconsole,chardev=$CON"
)
if [[ -n ${CONSOLE:-} ]]; then
  ARGV+=(-chardev "socket,server=on,wait=off,id=$CON,path=$CONSOLE")
else
  ARGV+=(-chardev "stdio,id=$CON")
fi

if [[ -n ${QGA:-} ]]; then
  ID='agent'
  ARGV+=(
    -chardev "socket,server=on,wait=off,id=$ID,path=$QGA"
    -device "virtserialport,chardev=$ID,name=org.qemu.guest_agent.0"
  )
fi

ARGV+=(-device virtio-rng-device)

if [[ -n ${QMP:-} ]]; then
  ARGV+=(-qmp "unix:$QMP,server,nowait")
fi

if [[ -n ${MONITOR:-} ]]; then
  ARGV+=(-monitor "unix:$MONITOR,server,nowait")
fi

CID="$(/run/current-system/sw/lib/libexec/qemu/vsock-cid.sh "$NAME")"
ARGV+=(-device "vhost-vsock-device,guest-cid=$CID")

if [[ -n ${TAP:-} ]]; then
  ID='br0'
  ARGV+=(
    -netdev "tap,vhost=on,id=$ID,ifname=$TAP,script=no,downscript=no"
    -device "virtio-net-device,netdev=$ID"
  )
fi

for IDX in "${!TAPS[@]}"; do
  ID="mv$IDX"
  MACVTAP="${TAPS[$IDX]}"
  SYS="/sys/class/net/$MACVTAP"
  IFI="$(< "$SYS/ifindex")"
  MACADDR="$(< "$SYS/address")"
  exec {FD}<> "/dev/tap$IFI"
  ARGV+=(
    -netdev "tap,vhost=on,id=$ID,fd=$FD"
    -device "virtio-net-device,netdev=$ID,mac=$MACADDR"
  )
done

if ((${#VIRTIOFS_SHARES[@]})); then
  ID='ram0'
  ARGV+=(
    -object "memory-backend-memfd,id=$ID,size=$MEM"
    -machine "memory-backend=$ID"
  )
fi

for IDX in "${!VIRTIOFS_SHARES[@]}"; do
  ID="mnt$IDX"
  SOCKET="${VIRTIOFS_SHARES[$IDX]}"
  ARGV+=(
    -chardev "socket,id=$ID,path=$SOCKET"
    -device "vhost-user-fs-device,chardev=$ID,tag=$ID"
  )
done

BLKDEV_OPTIONS=(
  raw
  file.aio=io_uring
  cache.direct=on
)
printf -v BLKOPTS -- '%s,' "${BLKDEV_OPTIONS[@]}"
for IDX in "${!DRIVES[@]}"; do
  ID="blk$IDX"
  DRIVE="${DRIVES[$IDX]}"
  if [[ -b $DRIVE ]]; then
    DRIVER='host_device'
  else
    DRIVER='file'
  fi
  ARGV+=(
    -object "iothread,id=io$IDX"
    -blockdev "${BLKOPTS}file.driver=$DRIVER,node-name=$ID,file.filename=$DRIVE"
    -device "virtio-blk-device,drive=$ID,iothread=io$IDX"
  )
done

ARGV+=("$@")

printf -- '%q ' "${ARGV[@]}"
printf -- '\n'
exec -- "${ARGV[@]}"
