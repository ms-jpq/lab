let
  tools = import ./tools.nix;

  # TODO: --executability https://github.com/RsyncProject/rsync/pull/1148
  rsync =
    { src, dst }:
    ''rsync --mkpath --recursive --links --keep-dirlinks --perms --chmod=u+w --exclude=/build.nix --exclude=/libexec/ --exclude=.gitignore -- "${src}/" "$out/${dst}"'';
in
{
  src,
  layers ? [ ],
  packages ? [ ],
}:
args@{ pkgs, facts }:
let
  package = src: {
    src = import (src + "/build.nix") { inherit pkgs src; };
    dst = "etc/local/nix/packages/${baseNameOf src}/";
  };
  layer = src: {
    src = import (src + "/build.nix") args;
    dst = "";
  };

  trees =
    map package packages
    ++ map layer layers
    ++ [
      {
        inherit src;
        dst = "";
      }
    ];

  lines = pkgs.lib.concatLines (map rsync trees ++ [ ''${./.}/render.sh m4 "$out" "${facts}"'' ]);
in
pkgs.runCommand "layer-${baseNameOf src}" {
  nativeBuildInputs = [ tools.default ];
  M4 = "${../packages/unix}/bin/m4.sh";
  SHELL_RC = tools.sh;
} lines
