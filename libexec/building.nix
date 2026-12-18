{
  pkgs,
  src,
  facts,
  layers ? [ ],
  packages ? [ ],
}:
let
  tools = ((import ../flake.nix).outputs { }).packages.${builtins.currentSystem};
  package = src: import (src + "/build.nix") { inherit pkgs src; };
in
pkgs.runCommand "layer-${baseNameOf src}"
  {
    nativeBuildInputs = [ tools.default ];
    M4 = "${../packages/unix}/bin/m4.sh";
    SHELL_RC = import ./shellrc.nix;
  }
  ''
    rsync --recursive --links --perms --chmod=u+w --exclude=/build.nix --exclude=.gitignore -- "${src}/" "$out/"
    ${pkgs.lib.concatMapStringsSep "\n" (src: ''
      rsync --recursive --links --perms --chmod=u+w --mkpath -- "${package src}/" "$out/etc/local/nix/packages/${baseNameOf src}/"
    '') packages}
    ${pkgs.lib.concatMapStringsSep "\n" (layer: ''
      rsync --recursive --links --perms --chmod=u+w --ignore-existing -- "${layer}/" "$out/"
    '') (pkgs.lib.reverseList layers)}
    ${./.}/render.sh m4 "$out" "${facts}"
  ''
