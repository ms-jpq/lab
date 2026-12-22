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
    if builtins.match "(etc|lib)/systemd/(system|user)/[^/]+[.]d/[^/]+[.]conf" path != null then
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
    let
      reserved = [
        "etc/systemd/system/"
        "etc/systemd/user/"
        "etc/udev/rules.d/"
      ];
    in
    if lib.hasPrefix "etc/" path && !lib.any (prefix: lib.hasPrefix prefix path) reserved then
      lib.removePrefix "etc/" path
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
