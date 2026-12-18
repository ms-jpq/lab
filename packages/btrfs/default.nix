{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    coreutils
    findutils
    gettext
    gnugrep
    gnused
  ];

  nixos.boot.supportedFilesystems = [ "btrfs" ];
}
