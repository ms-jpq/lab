{ pkgs, tracks, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [
      qrencode
      wireguard-tools
    ];
    systemd.packages = with pkgs; [ wireguard-tools ];

    boot.kernelModules = [ "wireguard" ];
    systemd.network.enable = true;
    systemd.services = tracks [
      {
        unit = "1-wg@";
        pattern = "etc/local/credentials/([^/]+)[.]wg-server[.]enc";
      }
      {
        unit = "1-wg@";
        pattern = "etc/local/default/.*[.]wg[.]env";
        reload = true;
      }
    ];
  };
}
