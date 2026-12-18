{ pkgs, src }:
pkgs.lib.cleanSourceWith {
  inherit src;
  filter =
    path: _:
    !(builtins.elem (baseNameOf path) [
      "build.nix"
      "default.nix"
      ".gitignore"
    ]);
}
