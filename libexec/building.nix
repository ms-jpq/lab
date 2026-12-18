let
  tools = import ./tools.nix;
in
{
  src,
  layers ? [ ],
  packages ? [ ],
}:
args@{ pkgs, facts }:
let
  trees = map (layer: import (layer + "/build.nix") args) layers;
  package = src: import (src + "/build.nix") { inherit pkgs src; };
  postBuildCommands = pkgs.lib.unique (
    pkgs.lib.concatMap (item: item.postBuildCommands or [ ]) (trees ++ map package packages)
  );

  # TODO: --executability https://github.com/RsyncProject/rsync/pull/1148
  rsync =
    src: dst:
    ''rsync --mkpath --recursive --links --keep-dirlinks --perms --chmod=u+w --exclude=/build.nix --exclude=/libexec/ --exclude=.gitignore -- "${src}/" "$out/${dst}"'';

  commands =
    map (tree: rsync tree "") trees
    ++ map (src: rsync (package src) "etc/local/nix/packages/${baseNameOf src}/") packages
    ++ [
      (rsync src "")
      ''${./.}/render.sh m4 "$out" "${facts}"''
    ]
    ++ postBuildCommands;
in
pkgs.runCommand "layer-${baseNameOf src}" {
  nativeBuildInputs = [ tools.default ];
  passthru = { inherit postBuildCommands; };
  M4 = "${../packages/unix}/bin/m4.sh";
  SHELL_RC = tools.sh;
} (pkgs.lib.concatLines commands)
