{
  pkgs ? import (builtins.fetchTarball "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst") { },
}:
let
  builds = pkgs.lib.filterAttrs (
    name: type: type == "directory" && builtins.pathExists (./. + "/${name}/build.nix")
  ) (builtins.readDir ./.);
in
pkgs.linkFarm "lab-package-builds" (
  pkgs.lib.mapAttrsToList (name: _: {
    inherit name;
    path = import (./. + "/${name}/build.nix") { inherit pkgs; };
  }) builds
)
