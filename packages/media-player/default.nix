{
  pkgs,
  src,
  ...
}:
let
  utils = import ../utils.nix;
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

  out =
    utils.runCommandPost "media-player"
      {
        inherit pkgs;
        src = source;
        nativeBuildInputs = [ pkgs.typescript ];
      }
      ''
        tsc --project "$out/lib/libexec/media/player"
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
