args@{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  layers = [ (import ../btrfs/build.nix args) ];
  packages = [
    ../../packages/nspawn
    ../../packages/nixos-guest
    ../../packages/vb
    ../../packages/dnsmasq
  ];
}
