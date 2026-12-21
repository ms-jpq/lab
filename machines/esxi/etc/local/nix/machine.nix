{ ... }:
{
  boot = {
    kernelParams = [ "intel_iommu=on" ];
    zfs.extraPools = [
      "orange"
      "purple"
    ];
  };
}
