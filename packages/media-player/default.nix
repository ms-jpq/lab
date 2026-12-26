{
  pkgs,
  src,
  ...
}:
let
  utils = import ../utils.nix;
in
{
  imports = [ ../media-user ];

  out =
    utils.runCommandPost "media-player"
      {
        inherit pkgs src;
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
