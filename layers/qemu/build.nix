{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  layers = [ (import ../nspawn/build.nix { inherit pkgs facts; }) ];
  packages = [
    ../../packages/qemu
    ../../packages/nixos-guest
    ../../packages/novnc
  ];
}
