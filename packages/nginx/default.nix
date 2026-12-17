{ pkgs, ... }:
let
  localCerts = import ../local-certs { inherit pkgs; };
in
{
  packages = [ ];

  nixos.services.nginx.package = pkgs.nginx.override {
    openssl = localCerts.openssl;
  };
}
