{ pkgs }:
let
  source = pkgs.lib.cleanSourceWith {
    src = ./libexec/media/player;
    filter =
      path: _:
      !(
        pkgs.lib.hasSuffix ".js" path
        || pkgs.lib.hasSuffix ".tsbuildinfo" path
        || baseNameOf path == "__pycache__"
      );
  };
in
pkgs.runCommand "media-player" { nativeBuildInputs = with pkgs; [ typescript ]; } ''
  tsc --project ${source} --outDir "$out/libexec/media/player"
''
