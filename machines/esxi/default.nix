{ ... }:
{
  imports = [
    ../../packages/_
    ../../packages/avahi
    ../../packages/iscsi-server
    ../../packages/nfs-server
    ../../packages/nspawn
    ../../packages/qemu
    ../../packages/samba
    ../../packages/service-monitor
    ../../packages/vb
    ../../packages/vfio
    ../../packages/wsdd
    ../../packages/zfs
  ];

  bootstrap = {
    disko.devices.disk.main.device = "/dev/disk/by-id/nvme-WD_BLACK_SN770_500GB_223821805689";
  };

  nixos = {
    boot = {
      kernelParams = [ "intel_iommu=on" ];
      zfs.extraPools = [
        "orange"
        "purple"
      ];
    };

    users = {
      groups.media.gid = 1000;
      users.media = {
        isSystemUser = true;
        uid = 1000;
        group = "media";
      };
    };
  };
}
