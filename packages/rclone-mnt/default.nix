{ pkgs, ... }:
{
  packages = [
    pkgs.rclone
  ];

  nixos.programs.fuse.enable = true;
}
