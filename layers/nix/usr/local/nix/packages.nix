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
      units = src + "/lib/systemd/system";
      services = lib.pipe (entries units) [
        lib.attrNames
        (map (lib.removeSuffix ".d"))
        (lib.filter (lib.hasSuffix ".service"))
        (map (lib.removeSuffix ".service"))
      ];
      wants = lib.filterAttrs (dir: type: type == "directory" && lib.hasSuffix ".target.wants" dir) (
        entries units
      );
    in
    {
      systemd = {
        packages = bundle;
        services = lib.genAttrs services (_: {
          overrideStrategy = "asDropin";
          restartTriggers = bundle;
        });
        targets = lib.mapAttrs' (
          dir: _:
          lib.nameValuePair (lib.removeSuffix ".target.wants" dir) {
            wants = lib.attrNames (lib.filterAttrs (_: type: type == "symlink") (entries (units + "/${dir}")));
          }
        ) wants;
      };

      environment = {
        systemPackages = bundle;
        pathsToLink = map (item: "/share/${item}") (lib.attrNames (entries (src + "/share")));
        etc = lib.optionalAttrs (builtins.pathExists etc) (
          lib.listToAttrs (
            map (
              file:
              let
                target = lib.removePrefix "${toString etc}/" (toString file);
              in
              lib.nameValuePair target { source = "${package}/etc/${target}"; }
            ) (lib.filesystem.listFilesRecursive etc)
          )
        );
      };

    };
in
{
  config = lib.mkMerge (lib.mapAttrsToList install packages);
}
