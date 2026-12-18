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
    (linkFarm "openvpn-vtun" {
      "lib/systemd/system/1-vtun@.service" = "${../vb/lib/systemd/system}/1-vb@.service";
    })
  ];
}
