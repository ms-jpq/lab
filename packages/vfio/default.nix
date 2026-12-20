{ pkgs, ... }:
{
  nixos.environment.systemPackages = with pkgs; [
    kmod
    pciutils
  ];
}
