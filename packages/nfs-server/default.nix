{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    coreutils
    gawk
    gettext
    gnused
    nfs-utils
  ];

  nixos.services.nfs.server.enable = true;
}
