{ pkgs, ... }:
{
  tracks = [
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

  nixos = {
    environment.systemPackages = with pkgs; [ xray ];
    services.xray = {
      enable = true;
      settings = { };
    };
  };
}
