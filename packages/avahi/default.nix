{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    coreutils
  ];

  nixos.services.avahi.enable = true;
}
