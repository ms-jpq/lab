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
  packages =
    map (install lib.mkDefault) (fn.listModules ../packages)
    ++ map (install lib.mkForce) (fn.listModules ../machines);
  allFiles = lib.concatMap (package: package.files) packages;

  units =
    root: restartTriggers:
    let
      system = root + "/systemd/system";
      rules = root + "/udev/rules.d";
    in
    {
      systemd = {
        targets = fn.systemdTargets system;
        user.targets = fn.systemdTargets (root + "/systemd/user");
        services = fn.systemdServices system (service: {
          enableDefaultPath = false;
          overrideStrategy = lib.mkIf (
            fn.isServiceInstance service || builtins.match "6-cgi-.+@" service != null
          ) "asDropin";
          inherit restartTriggers;
        });
      };
      services.udev.packages = lib.optional (builtins.pathExists rules) (
        pkgs.linkFarm "udev-rules" { "lib/udev/rules.d" = rules; }
      );
    };

  track =
    packageName:
    {
      patterns ? [ ],
      unit ? packageName,
      reload ? false,
      replace ? false,
      nixValues ? [ ],
    }:
    let
      trigger = if reload then "reloadTriggers" else "restartTriggers";
      match =
        file: pattern:
        let
          captures = builtins.match pattern file.path;
          name =
            if captures == null then
              null
            else if lib.hasSuffix "@" unit && captures != [ ] then
              unit + utils.escapeSystemdPath (builtins.head captures)
            else
              unit;
        in
        {
          ${name} = file.triggers;
        };
      matches =
        if patterns == [ ] then
          [ { ${unit} = [ ]; } ]
        else
          map (file: lib.mergeAttrsList (map (match file) patterns)) allFiles;
      settings =
        name: values:
        let
          instance = name != unit;
          triggers = nixValues ++ lib.concatLists values;
        in
        lib.optionalAttrs instance {
          overrideStrategy = "asDropin";
          enableDefaultPath = false;
        }
        // {
          ${trigger} =
            if replace then
              lib.mkForce triggers
            else if instance then
              config.systemd.services.${unit}.${trigger} ++ triggers
            else
              triggers;
        };
    in
    lib.zipAttrsWith settings matches;

  install =
    priority: src:
    let
      name = baseNameOf src;
      definition = import src (buildInputs {
        inherit
          pkgs
          src
          config
          packageNames
          ;
      });
      nixos = definition.nixos or { };

      paths = fn.packageFiles src;
      contents = fn.packageSource src;
      tree = pkgs.linkFarm name (
        lib.genAttrs' paths.tracked (path: lib.nameValuePair (fn.linkName path) "${contents}/${path}")
      );
      profileDirs = fn.profileDirs src;
      profile = pkgs.linkFarm name (lib.genAttrs profileDirs (dir: "${contents}/${dir}"));

      file =
        path:
        let
          original = src + "/${path}";
          source = "${tree}/${path}";
          etcName = fn.etcName path;
          selected =
            etcName == null
            || builtins.elem config.environment.etc.${etcName}.source [
              source
              original
            ];
        in
        {
          inherit path;
          etc.${etcName}.source = priority source;
          triggers = lib.optional selected "${path}=${builtins.hashFile "sha256" original}";
        };
      files = map file paths.tracked;
      credentials = lib.genAttrs' paths.credentials (
        path: lib.nameValuePair (fn.etcName path) { source = priority (src + "/${path}"); }
      );
    in
    {
      inherit files;
      module = {
        imports = [
          (units (src + "/lib") ([ tree ] ++ (nixos.environment.systemPackages or [ ])))
          { systemd.services = lib.mkMerge (map (track name) (definition.tracks or [ ])); }
          nixos
        ];
        environment = {
          etc = lib.mergeAttrsList (map (f: f.etc) files) // credentials;
          systemPackages = lib.optional (profileDirs != [ ]) profile;
        };
        systemd = {
          packages = [ tree ];
          tmpfiles.packages = lib.optional (fn.hasTmpfiles src) tree;
        };
      };
    };
in
{
  imports = map (package: package.module) packages;
  systemd.generatorPath = [ config.system.path ];
}
