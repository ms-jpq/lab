{ pkgs, ... }:
rec {
  openssl = pkgs.openssl_oqs;

  packages = with pkgs; [
    openssl
  ];
}
