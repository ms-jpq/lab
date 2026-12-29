{ pkgs, ... }:
{
  tracks = [
    {
      unit = "1-wg-reresolve@";
      nixValues = [ pkgs.wireguard-tools ];
      replace = true;
    }
    {
      unit = "1-wg-peer@";
      patterns = [ "lib/libexec/wireguard-peer/.*" ];
      replace = true;
    }
    {
      unit = "1-wg-peer@";
      patterns = [ "etc/local/credentials/([^/]+)[.]wg[.]conf[.]age[.]hash" ];
    }
  ];

  nixos = {
    environment.systemPackages = [ pkgs.wireguard-tools ];
    boot.kernelModules = [ "wireguard" ];
  };
}
