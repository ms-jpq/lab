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
  postBuildCommands = pkgs.lib.unique (
    pkgs.lib.concatMap (item: item.postBuildCommands or [ ]) (layers ++ map package packages)
  );

  # TODO: --executability https://github.com/RsyncProject/rsync/pull/1148
  rsync = src: dst: ''
    rsync --mkpath --recursive --links --keep-dirlinks --perms --chmod=u+w --exclude=/build.nix --exclude=/libexec/ --exclude=.gitignore -- "${src}/" "$out/${dst}"
  '';
in
pkgs.runCommand "layer-${baseNameOf src}"
  {
    nativeBuildInputs = [ tools.default ];
    passthru = { inherit postBuildCommands; };
    M4 = "${../packages/unix}/bin/m4.sh";
    SHELL_RC = import ./shellrc.nix;
  }
  ''
    ${pkgs.lib.concatMapStrings (layer: rsync layer "") layers}
    ${pkgs.lib.concatMapStrings (
      src: rsync (package src) "etc/local/nix/packages/${baseNameOf src}/"
    ) packages}
    ${rsync src ""}
    ${./.}/render.sh m4 "$out" "${facts}"
    ${pkgs.lib.concatStringsSep "\n" postBuildCommands}
  ''
