{ tracks, ... }:
{
  imports = [ ../openvpn ];

  nixos = {
    systemd.services = tracks [
      {
        unit = "1-ovpn-client@";
        pattern = "etc/local/credentials/([^/]+)[.]ovpn[.]age[.]hash";
      }
      {
        unit = "2-ovpn-client@";
        pattern = "etc/local/default/[^/]+[.]openvpn-client[.]env|etc/local/openvpn/[^/]+[.]ovpn|etc/local/mtls/ca[.]crt|etc/local/credentials/mtls[.]pem[.]age[.]hash|etc/local/credentials/tls-crypt-v1-server[.]key[.]age[.]hash";
      }
    ];
  };
}
