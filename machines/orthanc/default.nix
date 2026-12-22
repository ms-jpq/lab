{ pkgs, ... }:
{
  imports = [
    ../../packages/_
    ../../packages/llama-cpp
    ../../packages/macvlan
    ../../packages/nspawn
    ../../packages/nvidia
    ../../packages/qemu
    ../../packages/service-monitor
    ../../packages/vnet
    ../../packages/zfs
  ];

  bootstrap = {
    disko.devices.disk.main.device = "/dev/disk/by-id/nvme-WD_BLACK_SN770_2TB_234331802937";
  };

  nixos = {
    boot = {
      initrd.availableKernelModules.xhci_pci_prom21 = pkgs.lib.mkForce false;
      kernelParams = [ "amd_iommu=on" ];
      zfs.extraPools = [ "white" ];
    };
  };
}
