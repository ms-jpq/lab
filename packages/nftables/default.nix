{ pkgs, ... }:
{
  packages = [ pkgs.nftables ];

  nixos.systemd.services.nftables.enableDefaultPath = false;
}
