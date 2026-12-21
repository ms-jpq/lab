{ ... }:
{
  imports = [
    ../../packages/_
    ../../packages/avahi
    ../../packages/iscsi-server
    ../../packages/nfs-server
    ../../packages/samba
    ../../packages/service-monitor
    ../../packages/wsdd
  ];

  bootstrap = {
    disko.devices.disk.main.device = "/dev/disk/by-id/REPLACE_WITH_ROKU_BOOT_DISK_ID";
  };
}
