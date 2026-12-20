{ lib, ... }:
rec {
  entries = dir: if builtins.pathExists dir then builtins.readDir dir else { };

  namesOfType =
    type: dir:
    let
      files = entries dir;
    in
    builtins.filter (name: files.${name} == type) (builtins.attrNames files);

  directories = namesOfType "directory";
  symlinks = namesOfType "symlink";

  listModules =
    dir:
    lib.filter (path: builtins.pathExists (path + "/default.nix")) (
      map (name: dir + "/${name}") (builtins.attrNames (builtins.readDir dir))
    );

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
}
