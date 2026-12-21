{ pkgs, tracks, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [
      iproute2
      openvpn
    ];
    systemd.services = tracks [
      {
        unit = "1-ovpn-client@";
        pattern = "etc/local/credentials/([^/]+)[.]ovpn[.]age[.]hash";
      }
    ];
  };
}
