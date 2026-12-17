{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    coreutils
    findutils
    gnugrep
  ];

  nixos.boot.supportedFilesystems = [ "btrfs" ];
}
