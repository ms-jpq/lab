{ pkgs, ... }:
{
  packages = with pkgs; [
    nfs-utils
    bash
    coreutils
    gettext
  ];

  nixos.boot.supportedFilesystems = [ "nfs" ];
}
