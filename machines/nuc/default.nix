{ ... }:
{
  imports = [
    ../../packages/_
    ../../packages/avahi
    ../../packages/kata
    ../../packages/service-monitor
  ];

  bootstrap = {
    disko.devices.disk.main.device = "/dev/disk/by-id/nvme-WD_BLACK_SN750_SE_500GB_21320T805700";
  };
}
