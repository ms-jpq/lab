{ pkgs, ... }:
rec {
  openssl = pkgs.openssl_oqs;

  packages = [
    pkgs.coreutils
    openssl
  ];
}
