{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    coreutils
    moreutils
    gawk
    gettext
    gnused
    nfs-utils
  ];

  nixos.services.nfs.server.enable = true;
}
