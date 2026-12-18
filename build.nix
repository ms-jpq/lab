{ machine, facts }:
import (./machines + "/${machine}/build.nix") {
  inherit (import ./libexec/tools.nix) pkgs;
  inherit facts;
}
