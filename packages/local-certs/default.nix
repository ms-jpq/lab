{ pkgs, ... }:
rec {
  openssl = pkgs.openssl;
  packages = [ openssl ];
}
