{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  packages = [
    ../../packages/wireguard
    ../../packages/vb
    ../../packages/dnsmasq
  ];
}
