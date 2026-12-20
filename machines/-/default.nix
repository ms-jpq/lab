{ pkgs, ... }:
let
  inherit (pkgs) lib;
  inherit (import ../../layers/nix/etc/local/nix/libexec/utils.nix { inherit lib; }) listModules;
in
{
  imports = lib.subtractLists [ ../../packages/nvidia ] (
    listModules ../../packages ++ listModules ../../layers
  );
}
