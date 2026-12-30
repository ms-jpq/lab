{ ... }:
{
  imports = [
    ../../packages/_
    ../../packages/avahi
    ../../packages/flux
    ../../packages/kata
    ../../packages/openvpn-server
    ../../packages/service-monitor
    ../../packages/zfs
  ];

  bootstrap = {
    disko.devices.disk.main.device = "/dev/disk/by-id/nvme-WD_BLACK_SN750_SE_500GB_21320T805700";
  };

  nixos.boot.zfs.extraPools = [ "blue" ];
}
