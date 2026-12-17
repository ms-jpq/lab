{ lib, pkgs, ... }:
let
  entries = dir: if builtins.pathExists dir then builtins.readDir dir else { };
  packages = lib.filterAttrs (_: type: type == "directory") (entries ./packages);

  install =
    name: _:
    let
      src = ./packages + "/${name}";
      inherit (import src { inherit pkgs; }) packages;
      package = pkgs.runCommandLocal name { } "ln -sTnf -- '${src}' \"$out\"";
      bundle = [ package ] ++ packages;
      etc = src + "/etc";
      units = etc + "/systemd/system";
      files = lib.pipe etc [
        lib.filesystem.listFilesRecursive
        (map (file: lib.removePrefix "${toString etc}/" (toString file)))
        (lib.filter (target: !lib.hasPrefix "systemd/system/" target))
      ];
      services = lib.pipe (entries units) [
        lib.attrNames
        (map (lib.removeSuffix ".d"))
        (lib.filter (lib.hasSuffix ".service"))
        (map (lib.removeSuffix ".service"))
      ];
    in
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
        pathsToLink = map (item: "/share/${item}") (lib.attrNames (entries (src + "/share")));
        etc = lib.optionalAttrs (builtins.pathExists etc) (
          lib.genAttrs files (target: {
            source = "${package}/etc/${target}";
          })
        );
      };
    };
in
{
  config = lib.mkMerge (lib.mapAttrsToList install packages);
}
