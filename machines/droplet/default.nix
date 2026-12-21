{ ... }:
{
  imports = [
    ../../packages/_
    ../../packages/btrfs
    ../../packages/docker
    ../../packages/http-gateway
    ../../packages/k3s
    ../../packages/mail
    ../../packages/service-monitor
    ../../packages/vnet
    ../../packages/wireguard-server
    ../../packages/xray
  ];

  bootstrap = {
    disko.devices.disk.main.device = "/dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_drive-scsi0-0-0-0";
  };
}
