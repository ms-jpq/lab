{ tracks, ... }:
{
  imports = [
    ../../packages/_
    ../../packages/btrfs
    ../../packages/http-gateway
    ../../packages/k3s
    ../../packages/mail
    ../../packages/service-monitor
    ../../packages/vnet
    ../../packages/wireguard-server
    ../../packages/xray
  ];

  nixos.systemd.services = tracks [
    {
      unit = "0-zswap";
      patterns = [ "bin/sponge2[.]sh" ];
      replace = true;
    }
  ];

  bootstrap = {
    disko.devices.disk.main.device = "/dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_drive-scsi0-0-0-0";
  };
}
