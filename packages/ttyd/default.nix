{ pkgs, ... }:
{
  packages = [ pkgs.ttyd ];

  nixos.services.ttyd = {
    enable = true;
    writeable = true;
  };
}
