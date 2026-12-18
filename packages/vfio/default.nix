{ pkgs, ... }:
{
  packages = with pkgs; [
    kmod
    pciutils
  ];
}
