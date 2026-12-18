{ pkgs, ... }:
{
  packages = with pkgs; [
    nfs-utils
  ];

  nixos.services.nfs.server.enable = true;
}
