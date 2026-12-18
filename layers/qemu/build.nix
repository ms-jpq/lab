args@{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  layers = [ (import ../nspawn/build.nix args) ];
  packages = [
    ../../packages/qemu
    ../../packages/nixos-guest
    ../../packages/novnc
  ];
}
