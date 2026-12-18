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
      hasTmpfiles = lib.any (file: builtins.match "lib/tmpfiles[.]d/[^/]+[.]conf" file != null) files;
      etcFiles = map (lib.removePrefix "etc/") (lib.filter (lib.hasPrefix "etc/") files);
      systemUnits = src + "/lib/systemd/system";
      userUnits = src + "/lib/systemd/user";
      serviceNames = unitNames ".service" (
        map (lib.removeSuffix ".d") (lib.attrNames (entries systemUnits))
      );
    in
    {
      imports = [ (definition.nixos or { }) ];
      services.udev.packages = lib.optional (builtins.pathExists (src + "/lib/udev/rules.d")) tree;

      systemd = {
        packages = bundle;
        tmpfiles.packages = lib.optional hasTmpfiles tree;
        targets = wantedUnits systemUnits;
        user.targets = wantedUnits userUnits;
        services = lib.genAttrs serviceNames (service: {
          enableDefaultPath = false;
          overrideStrategy = lib.mkIf (builtins.match ".+@.+" service != null) "asDropin";
          restartTriggers = bundle;
        });
      };

      environment = {
        systemPackages = bundle;
        etc = lib.genAttrs etcFiles (target: {
          source = "${tree}/etc/${target}";
        });
      };
    };
in
{
  imports = map install (lib.reverseList (directories ../packages));
  systemd.generatorPath = [ config.system.path ];
}
