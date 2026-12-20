{ pkgs, ... }:
{
  nixos.environment.systemPackages = with pkgs; [
    git
    rclone
  ];
  nixos.users.groups.nginx = { };
}
