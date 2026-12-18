{ pkgs, ... }:
{
  packages = with pkgs; [
    (import ./build.nix { inherit pkgs; })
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
