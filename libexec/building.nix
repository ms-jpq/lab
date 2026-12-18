{
  pkgs,
  src,
  facts,
  layers ? [ ],
  packages ? [ ],
}:
let
  tools = ((import ../flake.nix).outputs { }).packages.${builtins.currentSystem};
  inputs = (map (src: import (src + "/build.nix") { inherit pkgs src; }) packages) ++ layers;
in
pkgs.runCommand "layer-${baseNameOf src}"
  {
    nativeBuildInputs = [ tools.default ];
    M4 = "${../packages/unix}/bin/m4.sh";
    SHELL_RC = import ./shellrc.nix;
  }
  ''
    rsync --recursive --links --perms --chmod=u+w --exclude=/build.nix --exclude=.gitignore -- "${src}/" "$out/"
    ${./.}/render.sh m4 "$out" "${facts}"
    ${pkgs.lib.concatMapStringsSep "\n" (layer: ''
      rsync --recursive --links --perms --chmod=u+w --ignore-existing -- "${layer}/" "$out/"
    '') (pkgs.lib.reverseList inputs)}
  ''
