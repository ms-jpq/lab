{ pkgs, ... }:
rec {
  nixos.environment.systemPackages = [ openssl ];
  openssl = pkgs.openssl;
}
