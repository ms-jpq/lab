{ pkgs, ... }:
{
  packages = [ pkgs.nftables ];

  nixos.networking.firewall.enable = false;
}
