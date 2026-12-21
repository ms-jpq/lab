{
  pkgs,
  src,
  tracks,
  vars,
  ...
}:
let
  utils = import ../utils.nix;
  localCert = pkgs.writeShellScript "local-cert.sh" (
    builtins.readFile ../local-certs/bin/local-cert.sh
  );
in
{
  imports = [ ../local-certs ];

  nixos.systemd.services = tracks [
    {
      unit = "nginx";
      pattern = "etc/local/credentials/mtls[.]pem[.]age[.]hash";
      priority = pkgs.lib.mkForce;
    }
    {
      unit = "nginx";
      pattern = "etc/local/mtls/.*";
      reload = true;
    }
  ];

  passthru.init-mtls-ca = utils.gpgEncrypt {
    inherit pkgs vars;
    name = "mtls-ca";
    file = "mtls.ca.pem";
    inputs = with pkgs; [
      openssl
      util-linux
    ];
    command =
      { out }:
      ''${localCert} --mode ca --name lab --out-cert "${out}/ca.crt" --out-key "${out}/ca.key" --out-pem /dev/stdout'';
  };

  out = utils.ageEncrypt {
    inherit pkgs src vars;
    file = "mtls.pem";
    inputs = with pkgs; [
      openssl
      util-linux
    ];
    command = { out }: ''
      mkdir -p -- "${out}/etc/local/mtls"
      ${vars.shell.gpgDecrypt} < ${<encrypted>}/mtls.ca.pem.asc > ./ca.pem

      ISSUE=(
        ${localCert}
        --mode peer
        --name ${pkgs.lib.escapeShellArg "${vars.machine}.home.arpa"}
        --in-ca-pem ./ca.pem
        --out-trust-anchor "${out}/etc/local/mtls/ca.crt"
        --out-cert ./peer.crt
        --out-key ./peer.key
        --out-pem /dev/stdout
      )
      "''${ISSUE[@]}"
    '';
  };
}
