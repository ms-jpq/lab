{ pkgs, tracks, ... }:
{
  nixos = {
    environment.systemPackages = [ pkgs.openvpn ];
    systemd.network.enable = true;
    systemd.services = tracks [
      {
        unit = "1-ovpn-client@";
        pattern = "etc/local/credentials/([^/]+)[.]ovpn[.]age[.]hash";
      }
    ];
  };
}
