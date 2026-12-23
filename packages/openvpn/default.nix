{
  pkgs,
  src,
  vars,
  ...
}:
let
  utils = import ../utils.nix;
  key = "tls-crypt-v1-server.key";
in
{
  imports = [
    ../mtls
    ../vnet
  ];

  nixos.users = {
    users.openvpn = {
      isSystemUser = true;
      group = "openvpn";
    };
    groups.openvpn = { };
  };
  nixos.environment.systemPackages = [ pkgs.openvpn ];
  nixos.systemd.packages = with pkgs; [ openvpn ];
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
