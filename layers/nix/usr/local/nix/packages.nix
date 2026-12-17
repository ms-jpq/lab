{ lib, pkgs, ... }:
let
  entries = dir: if builtins.pathExists dir then builtins.readDir dir else { };
  packages = lib.filterAttrs (_: type: type == "directory") (entries ./packages);

  install =
    name: _:
    let
      src = ./packages + "/${name}";
      definition = import src { inherit pkgs; };
      tree = pkgs.linkFarm name (lib.mapAttrs (entry: _: "${src}/${entry}") (entries src));
      bundle = [ tree ] ++ definition.packages;
      etc = src + "/etc";
      files = map (file: lib.removePrefix "${toString etc}/" (toString file)) (
        lib.filesystem.listFilesRecursive etc
      );
      services = lib.pipe (entries (src + "/lib/systemd/system")) [
        lib.attrNames
        (map (lib.removeSuffix ".d"))
        (lib.filter (lib.hasSuffix ".service"))
        (map (lib.removeSuffix ".service"))
      ];
    in
    lib.mkMerge [
      (definition.nixos or { })
      {
        systemd = {
          packages = bundle;
          services = lib.genAttrs services (_: {
            overrideStrategy = "asDropin";
            restartTriggers = bundle;
          });
        };

        environment = {
          systemPackages = bundle;
          etc = lib.optionalAttrs (builtins.pathExists etc) (
            lib.genAttrs files (target: {
              source = "${tree}/etc/${target}";
            })
          );
        };
      }
    ];
in
{
  config = lib.mkMerge (lib.mapAttrsToList install packages);
}
