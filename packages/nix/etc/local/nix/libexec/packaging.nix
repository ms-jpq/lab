{
  config,
  lib,
  pkgs,
  utils,
  ...
}:
let
  fn = import ./utils.nix { inherit lib; };
  buildInputs = import ./build-inputs.nix;
  packageNames = fn.directories ../packages;
  packages = map install (fn.listModules ../packages ++ fn.listModules ../machines);
  mappedEtcDirs = lib.filter (lib.hasPrefix "etc/") (lib.attrNames mappings);
  isEtcFile =
    file:
    lib.hasPrefix "etc/" file.path && !lib.any (dir: lib.hasPrefix "${dir}/" file.path) mappedEtcDirs;

  getProfileDirs =
    src:
    lib.filter (dir: builtins.pathExists (src + "/${dir}")) [
      "bin"
      "libexec"
      "share"
    ];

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

  isGlobalOverride = name: builtins.match "z?[0-9]-[.]service[.]d" name != null;

  unitNames =
    suffix: names:
    let
      units = if suffix == ".service" then map (lib.removeSuffix ".d") names else names;
    in
    map (lib.removeSuffix suffix) (lib.filter (lib.hasSuffix suffix) units);

  wantedUnits =
    units:
    lib.genAttrs (unitNames ".target.wants" (fn.directories units)) (target: {
      wants = fn.symlinks (units + "/${target}.target.wants");
    });

  mappings = {
    "lib/udev/rules.d" = { dir, ... }: {
      services.udev.packages = [ (pkgs.linkFarm "udev-rules" { "lib/udev/rules.d" = dir; }) ];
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
        services = unitNames ".service" (lib.filter (name: !isGlobalOverride name) names);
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

    "etc/systemd/system" = unit: mappings."lib/systemd/system" (unit // { bundle = [ ]; });

    "etc/systemd/user" = mappings."lib/systemd/user";

    "etc/udev/rules.d" = mappings."lib/udev/rules.d";

    etc =
      { etcFiles, src, ... }:
      let
        applyPriority = fn.priority src;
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
    src:
    let
      name = baseNameOf src;
      definition = import src (buildInputs {
        inherit
          pkgs
          src
          config
          packageNames
          ;
        tracks = tracks name;
      });

      paths = fn.listRelativeFiles src;
      links = lib.genAttrs' paths (fileLink src);
      tree = pkgs.linkFarm name links;
      bundle = [ tree ] ++ (definition.nixos.environment.systemPackages or [ ]);

      profileDirs = getProfileDirs src;
      profile = pkgs.linkFarm name (lib.genAttrs profileDirs (dir: src + "/${dir}"));

      files = map (packageFile src tree) paths;
      etcFiles = lib.filter isEtcFile files;

      activeMappings = lib.filterAttrs (path: _: builtins.pathExists (src + "/${path}")) mappings;
      register =
        path: apply:
        apply rec {
          dir = src + "/${path}";
          names = builtins.attrNames (builtins.readDir dir);
          inherit
            src
            tree
            bundle
            etcFiles
            ;
        };
    in
    {
      inherit files;
      module = {
        imports = lib.mapAttrsToList register activeMappings ++ [ (definition.nixos or { }) ];
        systemd.packages = [ tree ];
        environment.systemPackages = lib.optional (profileDirs != [ ]) profile;
      };
    };
in
{
  imports = map (package: package.module) packages;
  systemd.generatorPath = [ config.system.path ];
}
