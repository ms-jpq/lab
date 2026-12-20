{ machine, encrypted }:
import ./libexec/building.nix {
  src = ./machines + "/${machine}";
  inherit encrypted;
}
