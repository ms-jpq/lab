{
  pkgs,
  package,
  tools,
}:
let
  inherit (pkgs) lib;
  inherit (lib) fileset;
  run =
    name: inputs: sources: script:
    pkgs.runCommand "test-${name}"
      {
        nativeBuildInputs = inputs;
        src = fileset.toSource {
          root = ../.;
          fileset = fileset.unions sources;
        };
      }
      ''
        set -Eeuo pipefail
        shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

        cd -- "$src"
        ${script}
        touch -- "$out"
      '';
  dirs = lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./.);
  tests = lib.mapAttrs (
    dir: _:
    lib.concatMapAttrs (
      file: type:
      lib.optionalAttrs (type == "regular" && lib.hasSuffix ".nix" file) {
        ${lib.removeSuffix ".nix" file} =
          let
            test = import ./${dir}/${file} {
              inherit
                package
                pkgs
                run
                tools
                ;
            };
          in
          if lib.isDerivation test then test else pkgs.testers.runNixOSTest test;
      }
    ) (builtins.readDir ./${dir})
  ) dirs;

in
tests
// {
  all = pkgs.linkFarmFromDrvs "lab-tests" (lib.collect lib.isDerivation tests);
}
