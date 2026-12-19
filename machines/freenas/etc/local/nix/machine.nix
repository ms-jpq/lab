{ pkgs, ... }:
{
  boot = {
    kernelParams = [ "intel_iommu=on" ];
    zfs = {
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
