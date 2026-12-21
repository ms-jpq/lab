{ pkgs, tracks, ... }:
{
  nixos.environment.systemPackages = with pkgs; [ xray ];
  nixos.systemd.services = tracks [
    { pattern = "etc/local/credentials/xray[.]json[.]age[.]hash"; }
    {
      unit = "nginx";
      pattern = "etc/local/credentials/1-xray[.]nginx[.]age[.]hash";
      priority = pkgs.lib.mkForce;
    }
  ];
  nixos.services.xray = {
    enable = true;
    settings = { };
  };
}
