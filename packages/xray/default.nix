{ pkgs, tracks, ... }:
{
  nixos.environment.systemPackages = with pkgs; [ xray ];
  nixos.systemd.services = tracks [
    { pattern = "etc/local/credentials/xray[.]yml[.]age"; }
  ];
  nixos.services.xray = {
    enable = true;
    settings = { };
  };
}
