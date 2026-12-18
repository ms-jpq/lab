{ pkgs, ... }:
rec {
  openssl = pkgs.openssl_oqs;

  packages = [
    openssl
  ];
}
