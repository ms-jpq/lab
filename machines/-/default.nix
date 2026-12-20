{ pkgs, ... }:
let
  inherit (pkgs) lib;
  inherit (import ../../packages/nix/etc/local/nix/libexec/utils.nix { inherit lib; }) listModules;
in
{
  imports = lib.remove ../../packages/nvidia (listModules ../../packages);
}
