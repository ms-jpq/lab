{ pkgs, ... }@args:
let
  inherit (pkgs) lib;
  runTest = import ./runner.nix args;
  dirs = lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./.);
  tests = lib.mapAttrs (
    dir: _:
    lib.concatMapAttrs (
      file: type:
      lib.optionalAttrs (type == "regular" && lib.hasSuffix ".nix" file) {
        ${lib.removeSuffix ".nix" file} = runTest ./${dir}/${file};
      }
    ) (builtins.readDir ./${dir})
  ) dirs;

in
tests
// {
  all = pkgs.linkFarmFromDrvs "lab-tests" (lib.collect lib.isDerivation tests);
}
