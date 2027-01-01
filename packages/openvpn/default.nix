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

  nixos = {
    users = {
      users.openvpn = {
        isSystemUser = true;
        group = "openvpn";
      };
      groups.openvpn = { };
    };
    environment.systemPackages = [ pkgs.openvpn ];
    systemd.packages = [ pkgs.openvpn ];
  };

  passthru.init-tls-crypt =
    utils.runCommandInitSecret key
      {
        inherit pkgs vars;
        name = "ovpn-tls-crypt";
        runtimeInputs = [ pkgs.openvpn ];
      }
      ''
        openvpn --genkey tls-crypt
      '';

  out =
    utils.runCommandPost "openvpn"
      {
        inherit pkgs src;
        nativeBuildInputs = [
          pkgs.gnupg
          pkgs.sequoia-chameleon-gnupg
        ];
      }
      ''
        ${vars.shell.gpgDecrypt} < ${vars.encrypted}/${key}.asc | ${vars.shell.ageEncrypt key}
      '';
}
