{ pkgs, ... }:
{
  packages = with pkgs; [
    git
    rclone
  ];

  nixos.users.groups.nginx = { };
}
