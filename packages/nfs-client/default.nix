{ pkgs, ... }:
{
  nixos.environment.systemPackages = with pkgs; [
    nfs-utils
  ];
  nixos.systemd.packages = with pkgs; [ nfs-utils ];
  nixos.boot.supportedFilesystems = [ "nfs" ];
}
