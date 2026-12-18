{ pkgs, ... }:
{
  packages = with pkgs; [
    python3
    ffmpeg
  ];

  nixos = {
    environment.pathsToLink = [ "/libexec" ];
    users.groups = {
      nginx = { };
      render = { };
    };
  };
}
