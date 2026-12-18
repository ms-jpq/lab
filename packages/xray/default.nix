{ pkgs, ... }:
{
  packages = with pkgs; [ xray ];

  nixos.services.xray = {
    enable = true;
    settingsFile = "/etc/local/default/xray.yml";
  };
}
