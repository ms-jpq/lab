{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  packages = [
    ../../packages/k3s
  ];
}
