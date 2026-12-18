{
  pkgs,
  src,
  facts,
  layers ? [ ],
  packages ? [ ],
}:
let
  m4Command = pkgs.writeShellScriptBin "m4.sh" ''
    M4=${../packages/unix}/bin/m4.sh exec -- ${./m4.sh} - /dev/stdout ${facts} "$@"
  '';
  tools = ((import ../flake.nix).outputs { }).packages.${builtins.currentSystem};
  inputs = (map (src: import (src + "/build.nix") { inherit pkgs src; }) packages) ++ layers;
in
pkgs.runCommand "layer-${baseNameOf src}"
  {
    nativeBuildInputs = [
      tools.default
      m4Command
    ];
    SHELL_RC = import ./shellrc.nix;
  }
  ''
    rsync --recursive --links --perms --chmod=u+w --exclude=/build.nix --exclude=.gitignore -- "${src}/" "$out/"
    ${./render.sh} m4 "$out"
    ${pkgs.lib.concatMapStringsSep "\n" (layer: ''
      rsync --recursive --links --perms --chmod=u+w --ignore-existing -- "${layer}/" "$out/"
    '') (pkgs.lib.reverseList inputs)}
  ''
