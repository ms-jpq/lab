{ lib, pkgs, ... }:
let
  entries = dir: if builtins.pathExists dir then builtins.readDir dir else { };
  packages = lib.filterAttrs (_: type: type == "directory") (entries ./packages);

  wantedUnits =
    units:
    let
      isTarget = dir: type: type == "directory" && lib.hasSuffix ".target.wants" dir;
      isLink = _: type: type == "symlink";
    in
    lib.mapAttrs' (
      dir: _:
      lib.nameValuePair (lib.removeSuffix ".target.wants" dir) {
        wants = lib.attrNames (lib.filterAttrs isLink (entries (units + "/${dir}")));
      }
    ) (lib.filterAttrs isTarget (entries units));

  installPath =
    file:
    if builtins.match "lib/systemd/(system|user)/[^/]+[.]d/[^/]+[.]conf" file != null then
      "${dirOf file}/z-${baseNameOf file}"
    else
      file;

  install =
    name: _:
    let
      src = ./packages + "/${name}";
      definition = import src { inherit pkgs; };
      files = map (file: lib.removePrefix "${toString src}/" (toString file)) (
        lib.filesystem.listFilesRecursive src
      );
      tree = pkgs.linkFarm name (
        lib.genAttrs' files (file: lib.nameValuePair (installPath file) "${src}/${file}")
      );
      bundle = [ tree ] ++ definition.packages;
      etcFiles = map (lib.removePrefix "etc/") (lib.filter (lib.hasPrefix "etc/") files);
      units = src + "/lib/systemd";
      systemdSystem = lib.pipe (entries (units + "/system")) [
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
          targets = wantedUnits (units + "/system");
          user.targets = wantedUnits (units + "/user");
          services = lib.genAttrs systemdSystem (_: {
            overrideStrategy = "asDropin";
            restartTriggers = bundle;
          });
        };

        environment = {
          systemPackages = bundle;
          etc = lib.genAttrs etcFiles (target: {
            source = "${tree}/etc/${target}";
          });
        };
      }
    ];
in
{
  config = lib.mkMerge (lib.mapAttrsToList install packages);
}
