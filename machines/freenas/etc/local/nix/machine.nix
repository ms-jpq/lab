{ pkgs, ... }:
{
  boot = {
    kernelParams = [ "intel_iommu=on" ];
    zfs = {
      extraPools = [
        "black"
        "gold"
        "green"
        "red"
      ];
      requestEncryptionCredentials = false;
    };
  };
  environment.systemPackages = with pkgs; [
    figlet
    intel-media-driver
    rclone
    wireguard-tools
    yt-dlp
  ];
}
