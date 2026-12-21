{ tracks, ... }:
{
  imports = [
    ../dnsmasq
    ../openvpn
  ];

  nixos.systemd.services = tracks [
    {
      unit = "1-ovpn@";
      pattern = "etc/local/openvpn/[^/]+[.]ovpn|etc/local/mtls/ca[.]crt|etc/local/credentials/mtls[.]pem[.]age[.]hash|etc/local/credentials/tls-crypt-v1-server[.]key[.]age[.]hash";
    }
  ];
}
