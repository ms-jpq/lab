{ pkgs, ... }:
{
  imports = [
    ../dnsmasq
    ../openvpn
  ];

  nixos.users = {
    users.openvpn = {
      isSystemUser = true;
      group = "openvpn";
    };
    groups.openvpn = { };
  };

  tracks = [
    {
      unit = "1-ip-alloc@o\\x2dtcp0";
      replace = true;
    }
    {
      unit = "1-ip-alloc@o\\x2dudp0";
      replace = true;
    }
    {
      unit = "1-ovpn@";
      patterns = [
        "etc/local/openvpn/common[.]ovpn"
        "etc/local/openvpn/server[.]ovpn"
        "etc/local/mtls/ca[.]crt"
        "etc/local/credentials/mtls[.]pem[.]age[.]hash"
        "etc/local/credentials/tls-crypt-v1-server[.]key[.]age[.]hash"
        "lib/libexec/openvpn-server/session-state[.]sh"
      ];
      nixValues = [ pkgs.openvpn ];
      replace = true;
    }
    {
      unit = "1-ovpn@";
      patterns = [ "etc/local/openvpn/([^/]+)[.]server[.]ovpn" ];
    }
  ];
}
