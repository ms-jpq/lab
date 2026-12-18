{ pkgs, ... }:
let
  localCerts = import ../local-certs { inherit pkgs; };
in
{
  packages = with pkgs; [
    (openvpn.override { openssl = localCerts.openssl; })
    localCerts.openssl
  ];
}
