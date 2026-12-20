{ pkgs, ... }:
let
  all =
    dir:
    builtins.filter (path: builtins.pathExists (path + "/build.local.nix")) (
      map (name: dir + "/${name}") (builtins.attrNames (builtins.readDir dir))
    );
in
{
  packages = pkgs.lib.subtractLists [ ../../packages/nvidia ] (
    all ../../packages ++ all ../../layers
  );
}
