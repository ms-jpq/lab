{ pkgs, ... }:
{
  imports = [ ../netns ];

  nixos.environment.systemPackages = with pkgs; [
    qbittorrent-nox
    wireguard-tools
  ];
  nixos.systemd.packages = with pkgs; [
    qbittorrent-nox
    wireguard-tools
  ];
  nixos.boot.kernelModules = [ "wireguard" ];
}
