{ pkgs, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [ podman ];
    systemd.packages = with pkgs; [ podman ];
  };
}
