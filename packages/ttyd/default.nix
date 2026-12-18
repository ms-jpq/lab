{ pkgs, ... }:
{
  packages = with pkgs; [ ttyd ];

  nixos.services.ttyd = {
    enable = true;
    writeable = true;
  };
}
