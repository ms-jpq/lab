{ lib, ... }:
rec {
  entries = dir: if builtins.pathExists dir then builtins.readDir dir else { };

  namesOfType = type: dir: builtins.attrNames (lib.filterAttrs (_: kind: kind == type) (entries dir));

  directories = namesOfType "directory";
  symlinks = namesOfType "symlink";

  listModules =
    dir:
    lib.filter (path: builtins.pathExists (path + "/default.nix")) (
      map (name: dir + "/${name}") (builtins.attrNames (builtins.readDir dir))
    );

  linkName =
    path:
    if builtins.match "lib/systemd/(system|user)/[^/]+[.]d/[^/]+[.]conf" path != null then
      "${dirOf path}/z-${baseNameOf path}"
    else
      path;

  namedBySuffix =
    suffix: names:
    lib.genAttrs (map (lib.removeSuffix suffix) (lib.filter (lib.hasSuffix suffix) names));

  systemdTargets =
    dir:
    namedBySuffix ".target.wants" (directories dir) (target: {
      wants = symlinks (dir + "/${target}.target.wants");
    });

  systemdServices =
    dir: mkService:
    let
      services = builtins.attrNames (entries dir);
      dropins = lib.filter (lib.hasSuffix ".service.d") (directories dir);
      hasConfig = name: namesOfType "regular" (dir + "/${name}") != [ ];
    in
    namedBySuffix ".service" services mkService
    // namedBySuffix ".service.d" (lib.filter hasConfig dropins) mkService;

  isServiceInstance = name: builtins.match ".+@.+" name != null;

  etcName =
    path:
    if lib.hasPrefix "etc/" path then
      lib.removePrefix "etc/" path
    else if
      builtins.match "lib/systemd/(network|dnssd|[^/]+[.]d)/.*" path != null
      || builtins.match "lib/(sysctl|modprobe|modules-load)[.]d/.*" path != null
    then
      lib.removePrefix "lib/" path
    else
      null;

  hasTmpfiles =
    src: lib.any (lib.hasSuffix ".conf") (builtins.attrNames (entries (src + "/lib/tmpfiles.d")));

  profileDirs =
    src:
    lib.filter (dir: builtins.pathExists (src + "/${dir}")) [
      "bin"
      "lib/libexec"
      "share"
    ];

  isEncryptedCredential =
    path: lib.hasSuffix "/etc/local/credentials" (dirOf "/${path}") && lib.hasSuffix ".age" path;

  packageSource =
    src:
    builtins.path {
      path = src;
      filter = path: _: !isEncryptedCredential path;
    };

  packageFiles =
    src:
    let
      relative = file: lib.removePrefix "${toString src}/" (toString file);
      paths = map relative (lib.filesystem.listFilesRecursive src);
      groups = lib.partition isEncryptedCredential paths;
    in
    {
      tracked = groups.wrong;
      credentials = groups.right;
    };
}
