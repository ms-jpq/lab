{ ... }:
{
  imports = [
    ../../packages/_
    ../../packages/avahi
    ../../packages/kata
    ../../packages/service-monitor
  ];

  bootstrap = {
    disko.devices.disk.main.device = "/dev/disk/by-id/REPLACE_WITH_NUC_BOOT_DISK_ID";
  };
}
