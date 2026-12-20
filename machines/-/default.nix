{ pkgs, ... }:
let
  all =
    dir:
    builtins.filter (path: builtins.pathExists (path + "/default.nix")) (
      map (name: dir + "/${name}") (builtins.attrNames (builtins.readDir dir))
    );
in
{
  imports = pkgs.lib.subtractLists [ ../../packages/nvidia ] (all ../../packages ++ all ../../layers);
}
