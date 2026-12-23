{
  pkgs,
  src,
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

  tracks = [
    {
      unit = "nginx";
      patterns = [ "etc/local/credentials/mtls[.]pem[.]age[.]hash" ];
      replace = true;
    }
    {
      unit = "nginx";
      patterns = [ "etc/local/mtls/.*" ];
      reload = true;
    }
  ];

  nixos = { };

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
      TRUST="$(${vars.shell.decryptFacts} | sed -n 's/^ENV_MTLS_TRUST=//p')"
      case "$TRUST" in
      yes)
        MODE=peer
        ;;
      no)
        MODE=server
        ;;
      *)
        set -x
        exit 2
        ;;
      esac

      mkdir -p -- "${out}/etc/local/mtls"
      ${vars.shell.gpgDecrypt} < ${<encrypted>}/mtls.ca.pem.asc > ./ca.pem

      ISSUE=(
        ${localCert}
        --mode "$MODE"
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
