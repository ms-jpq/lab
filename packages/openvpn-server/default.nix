{ pkgs, tracks, ... }:
{
  imports = [
    ../dnsmasq
    ../mtls
    ../vb
  ];

  nixos.environment.systemPackages = [ pkgs.openvpn ];
  nixos.systemd.packages = with pkgs; [ openvpn ];
  nixos.systemd.services = tracks [
    {
      unit = "1-ovpn@";
      pattern = "etc/local/mtls/ca[.]crt|etc/local/credentials/mtls[.]pem[.]age[.]hash";
    }
  ];
}
