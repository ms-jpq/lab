{ pkgs, ... }:
let
  source = pkgs.lib.cleanSourceWith {
    src = ./src/media;
    filter =
      path: _:
      !(
        pkgs.lib.hasSuffix ".js" path
        || pkgs.lib.hasSuffix ".tsbuildinfo" path
        || baseNameOf path == "__pycache__"
      );
  };
  media = pkgs.runCommand "media" { nativeBuildInputs = [ pkgs.typescript ]; } ''
    mkdir --verbose --parents -- "$out/libexec"
    cp --verbose --recursive -- "${source}" "$out/libexec/media"
    chmod --verbose --recursive -- u+w "$out/libexec/media"
    tsc --project "$out/libexec/media/player"
  '';
in
{
  packages = [
    media
    pkgs.python3
    pkgs.ffmpeg
  ];

  nixos = {
    environment.pathsToLink = [ "/libexec" ];
    users.groups = {
      nginx = { };
      render = { };
    };
  };
}
