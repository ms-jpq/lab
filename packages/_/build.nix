{ pkgs, src }:
import ../../libexec/files.nix { inherit pkgs src; }
// {
  postBuildCommands = [ ''${./libexec/build.sh} "$out"'' ];
}
