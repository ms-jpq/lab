{ pkgs, ... }:
{
  packages = [
    pkgs.coreutils
    pkgs.openssl
  ];
}
