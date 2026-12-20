{ machine }:
import ./libexec/building.nix {
  src = ./machines + "/${machine}";
  encrypted = ./.encrypted;
}
