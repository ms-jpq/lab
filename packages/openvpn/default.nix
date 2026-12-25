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
  passthru.init-tls-crypt = utils.initSharedLocalSecret {
    inherit pkgs vars;
    name = "ovpn-tls-crypt";
    outputFile = key;
    runtimeInputs = [ pkgs.openvpn ];
    shellSnippet = _: "openvpn --genkey tls-crypt";
  };

  out = utils.ageEncrypt {
    inherit pkgs src vars;
    outputFile = key;
    nativeBuildInputs = [ ];
    shellSnippet = _: "${vars.shell.gpgDecrypt} < ${vars.encrypted}/${key}.asc";
  };
}
