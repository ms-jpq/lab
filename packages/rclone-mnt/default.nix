{ pkgs, ... }:
{
  packages = [
    pkgs.coreutils
    pkgs.rclone
    pkgs.util-linux
  ];

  nixos.programs.fuse.enable = true;
}
