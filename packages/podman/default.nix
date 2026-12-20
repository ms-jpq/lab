{ pkgs, ... }:
{
  nixos.environment.systemPackages = with pkgs; [ podman ];
  nixos.systemd.packages = with pkgs; [ podman ];
}
