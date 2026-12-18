{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    certbot
    coreutils
    gnused
    systemd
  ];
}
