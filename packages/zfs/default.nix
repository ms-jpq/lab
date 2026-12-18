{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    coreutils
    gawk
    gnugrep
    gnused
    parallel
  ];

  nixos.boot.supportedFilesystems = [ "zfs" ];
}
