{ pkgs, ... }:
{
  packages = with pkgs; [
    dnsdist
    microsocks
    ndisc6
    wireguard-tools
  ];

  nixos.services.dnsdist.enable = true;
}
