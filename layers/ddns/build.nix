{ pkgs }:
import ../../libexec/building.nix {
  inherit pkgs;
  src = ./.;
}
