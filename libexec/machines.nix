let
  names = builtins.attrNames (builtins.readDir ../machines);
  build = name: ../machines/${name}/default.nix;
  machines = builtins.filter (name: builtins.pathExists (build name)) names;
in
builtins.listToAttrs (
  map (name: {
    inherit name;
    value = import (build name);
  }) machines
)
