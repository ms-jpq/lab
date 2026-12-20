let
  names = builtins.attrNames (builtins.readDir ../machines);
  build = name: ../machines/${name}/build.local.nix;
  machines = builtins.filter (name: builtins.pathExists (build name)) names;
in
builtins.listToAttrs (
  map (name: {
    inherit name;
    value = import (build name);
  }) machines
)
