{ ... }:
{
  imports = [
    ../../packages/_
    ../../packages/avahi
    ../../packages/kata
    ../../packages/postgresql
    ../../packages/service-monitor
    ../../packages/telemetry-collector
    ../../packages/zfs
  ];

  bootstrap = {
    disko.devices.disk.main.device = "/dev/disk/by-id/nvme-WD_BLACK_SN750_SE_500GB_21320T805700";
  };

  nixos.boot.zfs.extraPools = [ "blue" ];
}
