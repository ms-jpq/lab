{
  pkgs,
  src,
  ...
}:
let
  source = pkgs.lib.cleanSourceWith {
    inherit src;
    filter =
      path: _:
      !(
        (
          pkgs.lib.hasPrefix "${toString src}/lib/libexec/media/player/" path && pkgs.lib.hasSuffix ".js" path
        )
        || pkgs.lib.hasSuffix ".tsbuildinfo" path
        || baseNameOf path == "__pycache__"
      );
  };
in
{
  imports = [ ../media-user ];

  out = pkgs.runCommand "media-player" { nativeBuildInputs = [ pkgs.typescript ]; } ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    tsc --project ${source}/lib/libexec/media/player --outDir "$out/lib/libexec/media/player"
    cp --recursive -- ${source}/. "$out/"
  '';

  nixos = {
    environment.systemPackages = with pkgs; [
      python3
      ffmpeg
    ];

    users.groups = {
      media-player = { };
      render = { };
    };
  };
}
