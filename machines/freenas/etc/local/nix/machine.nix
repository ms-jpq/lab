{ pkgs, ... }:
{
  boot.kernelParams = [ "intel_iommu=on" ];
  environment.systemPackages = with pkgs; [
    figlet
    intel-media-driver
    rclone
    wireguard-tools
    yt-dlp
  ];
}
