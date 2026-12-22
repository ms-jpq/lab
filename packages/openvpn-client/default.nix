{ pkgs, tracks, ... }:
{
  imports = [ ../openvpn ];

  nixos = {
    systemd.services = tracks [
      {
        unit = "1-ovpn-client@";
        nixValues = [ pkgs.openvpn ];
        replace = true;
      }
      {
        unit = "1-ovpn-client@";
        patterns = [ "etc/local/credentials/([^/]+)[.]ovpn[.]age[.]hash" ];
      }
      {
        unit = "2-ovpn-client@";
        patterns = [
          "etc/local/default/[^/]+[.]openvpn-client[.]env"
          "etc/local/openvpn-client/2-overrides[.]conf"
          "etc/local/openvpn/common[.]ovpn"
          "etc/local/openvpn/common-client[.]ovpn"
          "etc/local/openvpn/mtls-client[.]ovpn"
          "etc/local/mtls/ca[.]crt"
          "etc/local/credentials/mtls[.]pem[.]age[.]hash"
          "etc/local/credentials/tls-crypt-v1-server[.]key[.]age[.]hash"
        ];
        nixValues = [ pkgs.openvpn ];
        replace = true;
      }
    ];
  };
}
