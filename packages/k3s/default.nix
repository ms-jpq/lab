{ pkgs, ... }:
{
  packages = with pkgs; [
    k9s
    nftables
  ];

  nixos.services.k3s.enable = true;
}
