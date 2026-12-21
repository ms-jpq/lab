{ lib, ... }:
{
  boot = {
    initrd.availableKernelModules.xhci_pci_prom21 = lib.mkForce false;
    kernelParams = [ "amd_iommu=on" ];
    zfs.extraPools = [ "white" ];
  };
}
