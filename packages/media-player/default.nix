{
  pkgs,
  src ? ./.,
  ...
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
in
{
  files = [
    source
    (pkgs.runCommand "media-player" { nativeBuildInputs = with pkgs; [ typescript ]; } ''
      tsc --project ${source}/libexec/media/player --outDir "$out/libexec/media/player"
    '')
  ];

  nixos = {
    environment.systemPackages = with pkgs; [
      python3
      ffmpeg
    ];

    environment.pathsToLink = [ "/libexec" ];
    users.groups = {
      nginx = { };
      render = { };
    };
  };
}
