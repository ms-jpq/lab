{ pkgs, tracks, ... }:
{
  nixos.environment.systemPackages = with pkgs; [ xray ];
  nixos.systemd.services = tracks [
    {
      patterns = [ "etc/local/credentials/xray[.]json[.]age[.]hash" ];
      nixValues = [ pkgs.xray ];
      replace = true;
    }
    {
      unit = "nginx";
      patterns = [ "etc/local/credentials/1-xray[.]nginx[.]age[.]hash" ];
      replace = true;
    }
  ];
  nixos.services.xray = {
    enable = true;
    settings = { };
  };
}
