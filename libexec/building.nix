{ pkgs, src }:
let
  source = pkgs.lib.cleanSourceWith {
    inherit src;
    filter = path: _: path != "${toString src}/build.nix" && baseNameOf path != ".gitignore";
  };
in
pkgs.runCommand "layer-${baseNameOf src}" { } ''
  mkdir --parents -- "$out"
  cp --recursive --no-dereference -- "${source}/." "$out/"
''
