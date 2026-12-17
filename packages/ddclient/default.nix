{ pkgs, ... }:
{
  packages = [
    pkgs.coreutils
    pkgs.curl
    pkgs.ddclient
  ];
}
