{ pkgs, ... }:
{
  packages = with pkgs; [
    nfs-utils
  ];

  nixos.boot.supportedFilesystems = [ "nfs" ];
}
