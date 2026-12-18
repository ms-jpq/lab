{ pkgs, ... }:
{
  packages = with pkgs; [
    b3sum
    bash
    coreutils
    gettext
    jq
    m4
    moreutils
    perl
    qrencode
    wireguard-tools
  ];

  nixos = {
    boot.kernelModules = [ "wireguard" ];
    systemd.network.enable = true;
  };
}
