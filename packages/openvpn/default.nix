{ pkgs, ... }:
let
  localCerts = import ../local-certs { inherit pkgs; };
in
{
  packages = with pkgs; [
    (openvpn.override { openssl = localCerts.openssl; })
    bash
    coreutils
    gettext
    localCerts.openssl
    util-linux
  ];
}
