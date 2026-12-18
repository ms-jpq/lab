{ pkgs, ... }:
{
  packages = with pkgs; [
    rclone
  ];

  nixos.programs.fuse.enable = true;
}
