{ ... }:
{
  imports = [
    ../../packages/_
    ../../packages/btrfs
    ../../packages/cloudflare-warp
    ../../packages/http-gateway
    ../../packages/k3s
    ../../packages/mail
    ../../packages/nfs-server
    ../../packages/service-monitor
    ../../packages/vnet
    ../../packages/wireguard-server
    ../../packages/xray
  ];

  nixos = {
    boot.loader.systemd-boot.enable = false;
  };

  bootstrap = {
    boot.loader.systemd-boot.enable = false;
    disko.devices.disk.main = {
      device = "/dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_drive-scsi0-0-0-0";
      content.partitions.BIOS = {
        type = "EF02";
        size = "1M";
      };
    };
  };
}
