let
  helpers = lib: rec {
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
      name:
      if lib.hasPrefix "machine-" name then
        lib.mkForce
      else if lib.hasPrefix "layer-" name then
        lib.id
      else
        lib.mkDefault;

    listRelativeFiles =
      src:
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

    fileLink = src: file: lib.nameValuePair (zpadOverrides file) "${src}/${file}";

    etcFile = src: tree: file: {
      name = lib.removePrefix "etc/" file;
      source = "${tree}/${file}";
      hash = builtins.hashFile "sha256" (src + "/${file}");
    };

    isEtcFile =
      mappedEtcDirs: file:
      lib.hasPrefix "etc/" file && !lib.any (dir: lib.hasPrefix "${dir}/" file) mappedEtcDirs;

    unitNames =
      suffix: names:
      let
        units = if suffix == ".service" then map (lib.removeSuffix ".d") names else names;
      in
      map (lib.removeSuffix suffix) (lib.filter (lib.hasSuffix suffix) units);

    wantedUnits =
      units:
      lib.genAttrs (unitNames ".target.wants" (directories units)) (target: {
        wants = symlinks (units + "/${target}.target.wants");
      });
  };
in
{
  config,
  lib,
  pkgs,
  utils,
  ...
}:
let
  fn = helpers lib;
  packages = map install (fn.directories ../packages);
  mappedEtcDirs = lib.filter (lib.hasPrefix "etc/") (lib.attrNames mappings);
  allEtcFiles = lib.concatMap (package: package.etcFiles) packages;

  triggers =
    files:
    let
      selected = file: config.environment.etc.${file.name}.source == file.source;
    in
    map (file: "${file.name}=${file.hash}") (lib.filter selected files);

  trackEtc =
    {
      pattern,
      template ? null,
    }:
    let
      match = file: builtins.match pattern file.name;
      files = lib.filter (file: match file != null) allEtcFiles;
      instance = file: template + utils.escapeSystemdPath (builtins.head (match file));
      dropIn = _: group: {
        overrideStrategy = "asDropin";
        enableDefaultPath = false;
        restartTriggers = config.systemd.services.${template}.restartTriggers ++ triggers group;
      };
    in
    if template == null then triggers files else lib.mapAttrs dropIn (lib.groupBy instance files);

  mappings = {
    "lib/udev/rules.d" = { tree, ... }: {
      services.udev.packages = [ tree ];
    };

    "lib/tmpfiles.d" = { names, tree, ... }: {
      systemd.tmpfiles.packages = lib.optional (lib.any (lib.hasSuffix ".conf") names) tree;
    };

    "lib/systemd/user" = { dir, ... }: {
      systemd.user.targets = fn.wantedUnits dir;
    };

    "lib/systemd/system" =
      {
        dir,
        names,
        bundle,
        ...
      }:
      let
        services = fn.unitNames ".service" names;
      in
      {
        systemd = {
          targets = fn.wantedUnits dir;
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
        applyPriority = fn.priority tree.name;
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
      definition = import src { inherit config pkgs trackEtc; };

      files = fn.listRelativeFiles src;
      links = lib.genAttrs' files (fn.fileLink src);
      tree = pkgs.linkFarm name links;
      bundle = [ tree ] ++ definition.packages;

      etcPaths = lib.filter (fn.isEtcFile mappedEtcDirs) files;
      etcFiles = map (fn.etcFile src tree) etcPaths;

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
