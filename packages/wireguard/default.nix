{ pkgs, tracks, ... }:
{
  imports = [
    ../dnsmasq
    ../vb
  ];

  nixos = {
    users.groups.wireguard.members = [ "nginx" ];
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
        pattern = "etc/local/credentials/([^/]+)[.]wg-server[.]age[.]hash";
      }
      {
        unit = "1-wg@";
        pattern = "etc/local/default/.*[.]wg[.]env";
        reload = true;
      }
    ];
  };
}
