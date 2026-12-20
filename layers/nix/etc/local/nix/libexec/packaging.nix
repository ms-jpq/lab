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

    profileDirs =
      src:
      lib.filter (dir: builtins.pathExists (src + "/${dir}")) [
        "bin"
        "libexec"
        "share"
      ];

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

    packageFile = src: tree: file: {
      path = file;
      etcName = lib.removePrefix "etc/" file;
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
  isEtcFile = file: fn.isEtcFile mappedEtcDirs file.path;

  mappings = {
    "lib/udev/rules.d" = { dir, ... }: {
      services.udev.packages = [ (pkgs.linkFarm "udev-rules" { "lib/udev/rules.d" = dir; }) ];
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

    "etc/systemd/system" = args: mappings."lib/systemd/system" (args // { bundle = [ ]; });

    "etc/systemd/user" = mappings."lib/systemd/user";

    "etc/udev/rules.d" = mappings."lib/udev/rules.d";

    etc =
      { etcFiles, tree, ... }:
      let
        applyPriority = fn.priority tree.name;
      in
      {
        environment.etc = builtins.listToAttrs (
          map (file: lib.nameValuePair file.etcName { source = applyPriority file.source; }) etcFiles
        );
      };
  };

  tracks =
    packageName: specs:
    let
      allFiles = lib.concatMap (package: package.files) packages;
      selected = file: !isEtcFile file || config.environment.etc.${file.etcName}.source == file.source;
      triggers = files: map (file: "${file.path}=${file.hash}") (lib.filter selected files);

      match =
        unit: pattern: file:
        let
          captures = builtins.match pattern file.path;
          instance = unit + utils.escapeSystemdPath (builtins.head captures);
        in
        if captures == null then
          { }
        else if lib.hasSuffix "@" unit && captures != [ ] then
          { ${instance} = file; }
        else
          { ${unit} = file; };

      track =
        {
          pattern,
          unit ? packageName,
          reload ? false,
          priority ? lib.id,
        }:
        let
          trigger = if reload then "reloadTriggers" else "restartTriggers";
          settings =
            name: files:
            if name == unit then
              { ${trigger} = priority (triggers files); }
            else
              {
                overrideStrategy = "asDropin";
                enableDefaultPath = false;
                ${trigger} = config.systemd.services.${unit}.${trigger} ++ triggers files;
              };
        in
        lib.zipAttrsWith settings (map (match unit pattern) allFiles);
    in
    lib.zipAttrsWith (_: lib.mkMerge) (map track specs);

  install =
    name:
    let
      src = ../packages + "/${name}";
      remote = src + "/build.remote.nix";
      definition =
        if builtins.pathExists remote then
          import remote {
            inherit config pkgs;
            tracks = tracks name;
          }
        else
          { packages = [ ]; };

      paths = fn.listRelativeFiles src;
      links = lib.genAttrs' paths (fn.fileLink src);
      tree = pkgs.linkFarm name links;
      bundle = [ tree ] ++ definition.packages;

      profileDirs = fn.profileDirs src;
      profile = pkgs.linkFarm name (lib.genAttrs profileDirs (dir: src + "/${dir}"));

      files = map (fn.packageFile src tree) paths;
      etcFiles = lib.filter isEtcFile files;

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
      inherit files;
      module = {
        imports = lib.mapAttrsToList register activeMappings ++ [ (definition.nixos or { }) ];
        systemd.packages = bundle;
        environment.systemPackages = lib.optional (profileDirs != [ ]) profile ++ definition.packages;
      };
    };
in
{
  imports = map (package: package.module) packages;
  systemd.generatorPath = [ config.system.path ];
}
