{
  config,
  lib,
  pkgs,
  ...
}:
let
  entries = dir: if builtins.pathExists dir then builtins.readDir dir else { };
  namesOfType = type: dir: lib.attrNames (lib.filterAttrs (_: kind: kind == type) (entries dir));
  directories = namesOfType "directory";
  symlinks = namesOfType "symlink";

  unitNames = suffix: names: map (lib.removeSuffix suffix) (lib.filter (lib.hasSuffix suffix) names);

  wantedUnits =
    units:
    lib.genAttrs (unitNames ".target.wants" (directories units)) (target: {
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

    "lib/tmpfiles.d" = { dir, tree, ... }: {
      systemd.tmpfiles.packages = lib.optional (lib.any (lib.hasSuffix ".conf") (lib.attrNames (entries dir))) tree;
    };

    "lib/systemd/user" = { dir, ... }: {
      systemd.user.targets = wantedUnits dir;
    };

    "lib/systemd/system" =
      { dir, bundle, ... }:
      let
        services = unitNames ".service" (map (lib.removeSuffix ".d") (lib.attrNames (entries dir)));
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

    etc =
      { files, tree, ... }:
      let
        targets = map (lib.removePrefix "etc/") (lib.filter (lib.hasPrefix "etc/") files);
      in
      {
        environment.etc = lib.genAttrs targets (target: {
          source = "${tree}/etc/${target}";
        });
      };
  };

  install =
    name:
    let
      src = ../packages + "/${name}";
      definition = import src { inherit pkgs; };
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
        apply {
          dir = src + "/${path}";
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
  imports = map install (lib.reverseList (directories ../packages));
  systemd.generatorPath = [ config.system.path ];
}
