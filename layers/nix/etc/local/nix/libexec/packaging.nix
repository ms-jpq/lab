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

  priority =
    lib: name:
    if lib.hasPrefix "machine-" name then
      lib.mkForce
    else if lib.hasPrefix "layer-" name then
      lib.id
    else
      lib.mkDefault;

  listRelativeFiles =
    lib: src:
    let
      relative = file: lib.removePrefix "${toString src}/" (toString file);
    in
    map relative (lib.filesystem.listFilesRecursive src);

  zpadOverrides =
    file:
    if builtins.match "(etc|lib)/systemd/(system|user)/[^/]+[.]d/[^/]+[.]conf" file != null then
      "${dirOf file}/z-${baseNameOf file}"
    else
      file;

  fileLink =
    lib: src: file:
    lib.nameValuePair (zpadOverrides file) "${src}/${file}";

  etcFile = lib: tree: file: {
    name = lib.removePrefix "etc/" file;
    source = "${tree}/${file}";
  };

  isEtcFile =
    lib: mappedEtcDirs: file:
    lib.hasPrefix "etc/" file && !lib.any (dir: lib.hasPrefix "${dir}/" file) mappedEtcDirs;

  unitNames =
    lib: suffix: names:
    let
      units = if suffix == ".service" then map (lib.removeSuffix ".d") names else names;
    in
    map (lib.removeSuffix suffix) (lib.filter (lib.hasSuffix suffix) units);

  wantedUnits =
    lib: units:
    lib.genAttrs (unitNames lib ".target.wants" (directories units)) (target: {
      wants = symlinks (units + "/${target}.target.wants");
    });

in
{
  config,
  lib,
  pkgs,
  ...
}:
let
  packages = map install (directories ../packages);
  mappedEtcDirs = lib.filter (lib.hasPrefix "etc/") (lib.attrNames mappings);

  mappings = {
    "lib/udev/rules.d" = { tree, ... }: {
      services.udev.packages = [ tree ];
    };

    "lib/tmpfiles.d" = { names, tree, ... }: {
      systemd.tmpfiles.packages = lib.optional (lib.any (lib.hasSuffix ".conf") names) tree;
    };

    "lib/systemd/user" = { dir, ... }: {
      systemd.user.targets = wantedUnits lib dir;
    };

    "lib/systemd/system" =
      {
        dir,
        names,
        bundle,
        ...
      }:
      let
        services = unitNames lib ".service" names;
      in
      {
        systemd = {
          targets = wantedUnits lib dir;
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
      { etcFiles, tree, ... }:
      let
        applyPriority = priority lib tree.name;
      in
      {
        environment.etc = builtins.listToAttrs (
          map (file: lib.nameValuePair file.name { source = applyPriority file.source; }) etcFiles
        );
      };
  };

  install =
    name:
    let
      src = ../packages + "/${name}";
      definition = import src { inherit config pkgs; };

      files = listRelativeFiles lib src;
      links = lib.genAttrs' files (fileLink lib src);
      tree = pkgs.linkFarm name links;
      bundle = [ tree ] ++ definition.packages;

      etcPaths = lib.filter (isEtcFile lib mappedEtcDirs) files;
      etcFiles = map (etcFile lib tree) etcPaths;

      activeMappings = lib.filterAttrs (path: _: builtins.pathExists (src + "/${path}")) mappings;
      register =
        path: apply:
        apply rec {
          dir = src + "/${path}";
          names = builtins.attrNames (builtins.readDir dir);
          inherit tree bundle etcFiles;
        };
    in
    {
      inherit etcFiles;
      module = {
        imports = lib.mapAttrsToList register activeMappings ++ [ (definition.nixos or { }) ];
        systemd.packages = bundle;
        environment.systemPackages = bundle;
      };
    };
in
{
  imports = map (package: package.module) packages;
  systemd.generatorPath = [ config.system.path ];
}
