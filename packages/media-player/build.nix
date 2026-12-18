{
  pkgs,
  src ? ./.,
}:
let
  source = pkgs.lib.cleanSourceWith {
    inherit src;
    filter =
      path: _:
      !(
        (pkgs.lib.hasPrefix "${toString src}/libexec/media/player/" path && pkgs.lib.hasSuffix ".js" path)
        || pkgs.lib.hasSuffix ".tsbuildinfo" path
        || baseNameOf path == "__pycache__"
      );
  };
  files = import ../../libexec/files.nix {
    inherit pkgs;
    src = source;
  };
in
pkgs.runCommand "media-player" { nativeBuildInputs = with pkgs; [ typescript ]; } ''
  tsc --project ${files}/libexec/media/player --outDir "$out/libexec/media/player"
  cp -R -- ${files}/. "$out/"
''
