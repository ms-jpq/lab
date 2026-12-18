{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  packages = [
    ../../packages/openvpn
    ../../packages/vb
    ../../packages/dnsmasq
    ../../packages/local-certs
  ];
}
