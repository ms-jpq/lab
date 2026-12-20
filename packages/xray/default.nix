{ pkgs, tracks, ... }:
{
  nixos.environment.systemPackages = with pkgs; [ xray ];
  nixos.systemd.services = tracks [
    { pattern = "etc/local/credentials/xray[.]yml[.]enc"; }
  ];
  nixos.services.xray = {
    enable = true;
    settings = { };
  };
}
