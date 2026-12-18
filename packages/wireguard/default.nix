{ pkgs, ... }:
{
  packages = with pkgs; [
    qrencode
    wireguard-tools
  ];

  nixos = {
    boot.kernelModules = [ "wireguard" ];
    systemd.network.enable = true;
  };
}
