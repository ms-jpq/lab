{ pkgs, ... }:
{
  packages = with pkgs; [ nftables ];

  nixos.networking.firewall.enable = false;
}
