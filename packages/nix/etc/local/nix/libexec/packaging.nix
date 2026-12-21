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
  allFiles = lib.concatMap (package: package.files) packages;

  zpadOverrides =
    file:
    if builtins.match "(etc|lib)/systemd/(system|user)/[^/]+[.]d/[^/]+[.]conf" file != null then
      "${dirOf file}/z-${baseNameOf file}"
    else
      file;

  fileLink = src: file: lib.nameValuePair (zpadOverrides file) "${src}/${file}";

  entryNames = dir: builtins.attrNames (builtins.readDir dir);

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

  udevRules = dir: {
    services.udev.packages = [ (pkgs.linkFarm "udev-rules" { "lib/udev/rules.d" = dir; }) ];
  };

  userUnits = dir: {
    systemd.user.targets = wantedUnits dir;
  };

  systemUnits = restartTriggers: dir: {
    systemd.targets = wantedUnits dir;
    systemd.services = lib.genAttrs (unitNames ".service" (entryNames dir)) (service: {
      enableDefaultPath = false;
      overrideStrategy = lib.mkIf (builtins.match ".+@.+" service != null) "asDropin";
      inherit restartTriggers;
    });
  };

  selected =
    file:
    !file.isEtcFile
    || builtins.elem config.environment.etc.${file.etcName}.source [
      file.source
      file.original
    ];
  triggers = files: map (file: "${file.path}=${file.hash}") (lib.filter selected files);

  tracks =
    packageName: specs:
    let
      track =
        {
          pattern,
          unit ? packageName,
          reload ? false,
          priority ? lib.id,
        }:
        let
          match =
            file:
            let
              captures = builtins.match pattern file.path;
              instance = lib.hasSuffix "@" unit && captures != [ ];
              name = if instance then unit + utils.escapeSystemdPath (builtins.head captures) else unit;
            in
            lib.optionalAttrs (captures != null) { ${name} = file; };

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
        lib.zipAttrsWith settings (map match allFiles);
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

      exists = path: builtins.pathExists (src + "/${path}");
      profileDirs = lib.filter exists [
        "bin"
        "lib/libexec"
        "share"
      ];
      profile = pkgs.linkFarm name (lib.genAttrs profileDirs (dir: src + "/${dir}"));

      mappings = {
        "etc/systemd/system" = systemUnits [ ];
        "etc/systemd/user" = userUnits;
        "etc/udev/rules.d" = udevRules;
        "lib/systemd/system" = systemUnits bundle;
        "lib/systemd/user" = userUnits;
        "lib/udev/rules.d" = udevRules;
        "lib/tmpfiles.d" = dir: {
          systemd.tmpfiles.packages = lib.optional (lib.any (lib.hasSuffix ".conf") (entryNames dir)) tree;
        };
      };
      activeMappings = lib.filterAttrs (path: _: exists path) mappings;
      mappedDirs = lib.attrNames mappings;

      files = map (path: rec {
        inherit path;
        etcName = lib.removePrefix "etc/" path;
        isEtcFile = lib.hasPrefix "etc/" path && !lib.any (dir: lib.hasPrefix "${dir}/" path) mappedDirs;
        source = "${tree}/${path}";
        original = src + "/${path}";
        hash = builtins.hashFile "sha256" original;
      }) paths;
      etcFiles = lib.filter (file: file.isEtcFile) files;
    in
    {
      inherit files;
      module = {
        imports = lib.mapAttrsToList (path: apply: apply (src + "/${path}")) activeMappings ++ [
          (definition.nixos or { })
        ];
        environment.etc = lib.genAttrs' etcFiles (
          file:
          lib.nameValuePair file.etcName {
            source = fn.priority src file.source;
          }
        );
        systemd.packages = [ tree ];
        environment.systemPackages = lib.optional (profileDirs != [ ]) profile;
      };
    };
in
{
  imports = map (package: package.module) packages;
  systemd.generatorPath = [ config.system.path ];
}
