{ ... }:
{
  imports = [
    ../../packages/_
    ../../packages/avahi
    ../../packages/guacamole
    ../../packages/iscsi-server
    ../../packages/macvlan
    ../../packages/nfs-server
    ../../packages/nspawn
    ../../packages/qemu
    ../../packages/samba
    ../../packages/service-monitor
    ../../packages/sssd
    ../../packages/versitygw
    ../../packages/vnet
    ../../packages/vfio
    ../../packages/wsdd
    ../../packages/zfs
  ];

  bootstrap = {
    disko.devices.disk.main.device = "/dev/disk/by-id/nvme-WD_BLACK_SN770_500GB_223821805689";
  };

  nixos = {
    networking.interfaces.enp7s0.useDHCP = true;

    boot = {
      kernelParams = [ "intel_iommu=on" ];
      zfs.extraPools = [
        "orange"
        "purple"
      ];
    };

  };
}
