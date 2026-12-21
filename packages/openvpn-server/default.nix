{
  pkgs,
  src,
  tracks,
  vars,
  ...
}:
let
  utils = import ../utils.nix;
  key = "tls-crypt-v1-server.key";
in
{
  imports = [
    ../dnsmasq
    ../mtls
    ../vnet
  ];

  nixos.environment.systemPackages = [ pkgs.openvpn ];
  nixos.systemd.packages = with pkgs; [ openvpn ];
  nixos.systemd.services = tracks [
    {
      unit = "1-ovpn@";
      pattern = "etc/local/mtls/ca[.]crt|etc/local/credentials/mtls[.]pem[.]age[.]hash|etc/local/credentials/tls-crypt-v1-server[.]key[.]age[.]hash";
    }
  ];

  passthru.init-tls-crypt = utils.gpgEncrypt {
    inherit pkgs vars;
    name = "ovpn-tls-crypt";
    file = key;
    inputs = [ pkgs.openvpn ];
    command = _: "openvpn --genkey tls-crypt";
  };

  out = utils.ageEncrypt {
    inherit pkgs src vars;
    file = key;
    inputs = [ ];
    command = _: "${vars.shell.gpgDecrypt} < ${<encrypted>}/${key}.asc";
  };
}
