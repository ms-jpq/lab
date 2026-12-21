{ pkgs, tracks, ... }:
{
  imports = [ ../vnet ];

  nixos = {
    environment.systemPackages = [ pkgs.openvpn ];
    systemd.services = tracks [
      {
        unit = "1-ovpn-client@";
        pattern = "etc/local/credentials/([^/]+)[.]ovpn[.]age[.]hash";
      }
    ];
  };
}
