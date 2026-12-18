{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  packages = [
    ../../packages/journal-remote
  ];
}
