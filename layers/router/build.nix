{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  packages = [
    ../../packages/chrony
    ../../packages/router
    ../../packages/vb
    ../../packages/dnsmasq
    ../../packages/unbound
  ];
}
