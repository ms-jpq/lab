{ pkgs, ... }:
{
  packages = with pkgs; [ xray ];

  nixos.services.xray = {
    enable = true;
    settings = { };
  };
}
