let
  entries = dir: if builtins.pathExists dir then builtins.readDir dir else { };

  namesOfType =
    type: dir:
    let
      files = entries dir;
    in
    builtins.filter (name: files.${name} == type) (builtins.attrNames files);

  directories = namesOfType "directory";
  symlinks = namesOfType "symlink";

  unitNames =
    lib: suffix: names:
    map (lib.removeSuffix suffix) (lib.filter (lib.hasSuffix suffix) names);
in
{
  config,
  lib,
  pkgs,
  ...
}:
let
  wantedUnits =
    units:
    lib.genAttrs (unitNames lib ".target.wants" (directories units)) (target: {
      wants = symlinks (units + "/${target}.target.wants");
    });

  installPath =
    file:
    if builtins.match "lib/systemd/(system|user)/[^/]+[.]d/[^/]+[.]conf" file != null then
      "${dirOf file}/z-${baseNameOf file}"
    else
      file;

  mappings = {
    "lib/udev/rules.d" = { tree, ... }: {
      services.udev.packages = [ tree ];
    };

    "lib/tmpfiles.d" = { names, tree, ... }: {
      systemd.tmpfiles.packages = lib.optional (lib.any (lib.hasSuffix ".conf") names) tree;
    };

    "lib/systemd/user" = { dir, ... }: {
      systemd.user.targets = wantedUnits dir;
    };

    "lib/systemd/system" =
      {
        dir,
        names,
        bundle,
        ...
      }:
      let
        services = unitNames lib ".service" (map (lib.removeSuffix ".d") names);
      in
      {
        systemd = {
          targets = wantedUnits dir;
          services = lib.genAttrs services (service: {
            enableDefaultPath = false;
            overrideStrategy = lib.mkIf (builtins.match ".+@.+" service != null) "asDropin";
            restartTriggers = bundle;
          });
        };
      };

    "etc/systemd/system" = mappings."lib/systemd/system";

    "etc/systemd/user" = mappings."lib/systemd/user";

    "etc/udev/rules.d" = mappings."lib/udev/rules.d";

    etc =
      { files, tree, ... }:
      let
        mapped = lib.filter (lib.hasPrefix "etc/") (lib.attrNames mappings);
        isConfig = file: lib.hasPrefix "etc/" file && !lib.any (dir: lib.hasPrefix "${dir}/" file) mapped;
        priority =
          if lib.hasPrefix "machine-" tree.name then
            lib.mkForce
          else if lib.hasPrefix "layer-" tree.name then
            lib.id
          else
            lib.mkDefault;
      in
      {
        environment.etc = lib.genAttrs' (lib.filter isConfig files) (
          file: lib.nameValuePair (lib.removePrefix "etc/" file) { source = priority "${tree}/${file}"; }
        );
      };
  };

  install =
    name:
    let
      src = ../packages + "/${name}";
      definition = import src { inherit config pkgs; };
      files = map (file: lib.removePrefix "${toString src}/" (toString file)) (
        lib.filesystem.listFilesRecursive src
      );
      tree = pkgs.linkFarm name (
        lib.genAttrs' files (file: lib.nameValuePair (installPath file) "${src}/${file}")
      );
      bundle = [ tree ] ++ definition.packages;
      present = lib.filterAttrs (path: _: builtins.pathExists (src + "/${path}")) mappings;
      register =
        path: apply:
        apply rec {
          dir = src + "/${path}";
          names = builtins.attrNames (builtins.readDir dir);
          inherit tree bundle files;
        };
    in
    {
      imports = lib.mapAttrsToList register present ++ [ (definition.nixos or { }) ];
      systemd.packages = bundle;
      environment.systemPackages = bundle;
    };
in
{
  imports = map install (directories ../packages);
  systemd.generatorPath = [ config.system.path ];
}
