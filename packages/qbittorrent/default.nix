{ pkgs, ... }:
{
  packages = with pkgs; [
    qbittorrent-nox
    wireguard-tools
  ];

  nixos.boot.kernelModules = [ "wireguard" ];
}
