{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    coreutils
    gawk
    moreutils
  ];

  nixos.services.avahi.enable = true;
}
