{ machine, facts }:
import (./machines + "/${machine}/build.nix") {
  pkgs = (import (import ./libexec/shellrc.nix) { }).channels.stable;
  inherit facts;
}
