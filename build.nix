{ machine, facts }:
import ./libexec/building.nix {
  src = ./machines + "/${machine}";
  inherit (import ./libexec/tools.nix) pkgs;
  inherit facts;
}
