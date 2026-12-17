{ pkgs, ... }:
{
  packages = [ pkgs.nfs-utils ];

  nixos.services.nfs.server.enable = true;
}
